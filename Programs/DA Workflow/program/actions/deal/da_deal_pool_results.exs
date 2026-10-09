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
deal_udfd = deal.udfd || %{}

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
  "L11" => "Fully disbursed", "L13" => "Live loan (POS above zero)", "S1" => "CERSAI registration", "S2" => "LTV at sanction", "BN" => "Bounces in 12 months", "RT" => "In refreshed tape"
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
  # Read the deal's own loans by ID (loan_keys written by the intake), 200 at a time: scales to 1,000-loan books.
  (fn ->
    keys = deal_udfd |> Map.get("loan_keys") |> to_string() |> String.split("\n", trim: true) |> Enum.map(&String.trim/1)
    if keys == [] do
      case Dash.Applications.list_applications(%{filters: [%{field: :branch_name, op: :==, value: originator}], page_size: 1000}) do
        {:ok, {apps, _}} -> apps
        _ -> []
      end
    else
      keys |> Enum.chunk_every(200) |> Enum.flat_map(fn chunk ->
        case Dash.Applications.list_applications(%{filters: [%{field: :lender_unique_id, op: :in, value: chunk}], page_size: 1000}) do
          {:ok, {apps, _}} -> apps
          _ -> []
        end
      end)
    end
  end).()
  |> then(fn apps -> {:ok, {apps, nil}} end)
  |> case do
    {:ok, {apps, _meta}} ->
      apps
      |> Enum.filter(fn a -> to_string(a.product_id) == pool_product_id and a.archived != true and text.(a.udfd, "deal_code") == deal_code end)
      |> Enum.sort_by(fn a -> text.(a.udfd, "orig_loan_id") end)
    _ -> []
  end

# Screening counts cover the latest tape only; loans the originator removed are counted apart and shown in the change review.
loans_all = loans
removed = Enum.filter(loans_all, fn a -> text.(a.udfd, "refresh_movement") == "Not in refreshed tape" end)
loans = loans_all -- removed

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
  [text.(u, "orig_loan_id"), to_string(a.primary_borrower || "-"), rupees.(pos_of.(u)), Map.get(badge, group_of.(a)), (case text.(u, "refresh_movement") do "" -> "-"; m -> m end), terms, reason, dd]
end
header = ["Loan ID", "Borrower", "Principal outstanding", "Result", "Since refresh", "Terms not met", "Reason", "DD outcome"]
group_table = fn key, title ->
  rows = Enum.map(Map.get(groups, key, []), row)
  rows = if rows == [], do: [["No loans", "", "", "", "", "", "", ""]], else: rows
  table(title, :table, [header | rows])
end
count = fn key -> length(Map.get(groups, key, [])) end
pos_sum = fn key -> Map.get(groups, key, []) |> Enum.map(fn a -> pos_of.(a.udfd) end) |> Enum.sum() end

summary_rows =
  ([{:approved, "Approved"}, {:soft, "Soft rejected (waivable: can be included with a reason)"}, {:hard, "Hard rejected (blocking: cannot be bought)"}] ++
    (if count.(:missing) > 0, do: [{:missing, "Data missing"}], else: []))
  |> Enum.map(fn {k, label} -> [Map.get(badge, k), label, Integer.to_string(count.(k)), rupees.(pos_sum.(k))] end)
summary_rows = summary_rows ++ [["", "Total in the latest tape", Integer.to_string(length(loans)), rupees.(Enum.sum(Enum.map(loans, fn a -> pos_of.(a.udfd) end)))]] ++
  (if removed == [], do: [], else: [["", "Removed by the originator from the refreshed tape (not counted above)", Integer.to_string(length(removed)), "-"]])

info = section(info, "Pool screening results", :section, [table("POOL SCREENING SUMMARY", :table, [["", "Group", "Loans", "Principal outstanding"] | summary_rows])])
info = section(info, "Approved (#{count.(:approved)})", :section, [group_table.(:approved, "APPROVED LOANS")])
info = section(info, "Soft rejected (#{count.(:soft)})", :section, [group_table.(:soft, "SOFT REJECTED LOANS")])
info = section(info, "Hard rejected (#{count.(:hard)})", :section, [group_table.(:hard, "HARD REJECTED LOANS")])
info = if count.(:missing) > 0, do: section(info, "Data missing (#{count.(:missing)})", :section, [group_table.(:missing, "LOANS WITH MISSING DATA")]), else: info


# ---- Changes since the first upload (9 Oct 2026). Shown only after a refresh. Three short layers so the reviewer is not
# overwhelmed: (1) at a glance by movement, (2) only the loans whose result changed, with only the figures that changed,
# (3) other loans only if a risk figure changed; routine repayments are one summary line. Compares against first_* values
# (set once by the intake), falling back to prev_* for loans refreshed before first_* existed.
loans = loans_all
refreshed = Enum.filter(loans, fn a -> text.(a.udfd, "refresh_movement") != "" or text.(a.udfd, "added_at_refresh") == "Yes" end)
info =
  if refreshed == [] do
    info
  else
    first = fn u, k -> case text.(u, "first_" <> k) do "" -> text.(u, "prev_" <> k); v -> v end end
    movement_of = fn a -> case text.(a.udfd, "refresh_movement") do "" -> "Added at refresh"; m -> m end end
    to_paise = fn v -> case Float.parse(v) do {n, _} -> n / 100; :error -> nil end end
    result_badge = fn
      "ELIGIBLE" -> ["badge-success", "Eligible"]
      "REJECTED_SOFT" -> ["badge-warning", "Soft rejected"]
      "REJECTED_HARD" -> ["badge-error", "Hard rejected"]
      "" -> "-"
      other -> other
    end
    move_badge = %{
      "Newly rejected" => ["badge-error", "Newly rejected"], "Not in refreshed tape" => ["badge-error", "Not in refreshed tape"],
      "Closed or prepaid" => ["badge-info", "Closed or prepaid"], "Added at refresh" => ["badge-info", "Added at refresh"],
      "Now eligible" => ["badge-success", "Now eligible"], "Still eligible" => ["badge-success", "Still eligible"], "Still rejected" => ["badge-warning", "Still rejected"]
    }
    order = ["Newly rejected", "Not in refreshed tape", "Closed or prepaid", "Added at refresh", "Now eligible", "Still eligible", "Still rejected"]
    groups_m = Enum.group_by(loans, movement_of)
    # A loan dropped from the refreshed tape was never updated, so its current figures are still its first-upload figures.
    pos_before = fn a -> to_paise.(first.(a.udfd, "pos_paise")) || pos_of.(a.udfd) end
    sum_r = fn list, f -> list |> Enum.map(f) |> Enum.reject(&is_nil/1) |> Enum.sum() end
    cut_from = loans |> Enum.map(fn a -> first.(a.udfd, "cut_off_date") end) |> Enum.reject(&(&1 == "")) |> Enum.min(fn -> "-" end)
    cut_to = text.(deal_udfd, "cut_off_date")

    glance =
      order
      |> Enum.filter(&Map.has_key?(groups_m, &1))
      |> Enum.map(fn m ->
        l = Map.get(groups_m, m)
        before = sum_r.(l, pos_before)
        now = if m == "Not in refreshed tape", do: 0, else: sum_r.(l, fn a -> pos_of.(a.udfd) end)
        [Map.get(move_badge, m, m), Integer.to_string(length(l)), (if m == "Added at refresh", do: "-", else: rupees.(before)), rupees.(now)]
      end)

    # Only the figures that changed, in plain words.
    figures = [{"overdue_at_cutoff", "Overdue", :rs}, {"current_dpd", "DPD", :n}, {"max_dpd_since_inception", "Max DPD", :n}, {"bounces_last_12m", "Bounces", :n}]
    fmt = fn v, kind -> case {kind, Float.parse(v)} do {:rs, {n, _}} -> rupees.(n); {_, {n, _}} -> n |> round() |> Integer.to_string(); _ -> (if v == "", do: "-", else: v) end end
    risk_changes = fn a ->
      u = a.udfd
      for {k, label, kind} <- figures, b = first.(u, k), b != "", n = text.(u, k), Float.parse(b) != Float.parse(n), do: "#{label} #{fmt.(b, kind)} → #{fmt.(n, kind)}"
    end
    what_changed = fn a ->
      u = a.udfd
      case movement_of.(a) do
        "Not in refreshed tape" -> "Removed by the originator from the refreshed tape"
        "Added at refresh" -> "New loan in the refreshed tape"
        "Closed or prepaid" -> "Principal outstanding #{rupees.(pos_before.(a) || 0)} → Rs 0"
        _ -> case risk_changes.(a) do [] -> "Principal outstanding #{rupees.(pos_before.(a) || 0)} → #{rupees.(pos_of.(u))}"; l -> Enum.join(l, " · ") end
      end
    end
    changed_result = Enum.filter(loans, fn a -> movement_of.(a) in ["Newly rejected", "Now eligible", "Closed or prepaid", "Not in refreshed tape", "Added at refresh"] end) |> Enum.sort_by(fn a -> {Enum.find_index(order, &(&1 == movement_of.(a))), text.(a.udfd, "orig_loan_id")} end)
    result_rows = Enum.map(changed_result, fn a ->
      u = a.udfd
      [text.(u, "orig_loan_id"), Map.get(move_badge, movement_of.(a), movement_of.(a)), (if movement_of.(a) == "Added at refresh", do: "-", else: result_badge.(first.(u, "screening_result"))), result_badge.(text.(u, "screening_result")), what_changed.(a), (case reason_text.(u) do "" -> "-"; r -> r end)]
    end)
    steady = Enum.filter(loans, fn a -> movement_of.(a) in ["Still eligible", "Still rejected"] end)
    risk_rows = for a <- steady, rc = risk_changes.(a), rc != [], do: [text.(a.udfd, "orig_loan_id"), Map.get(move_badge, movement_of.(a)), result_badge.(text.(a.udfd, "screening_result")), Enum.join(rc, " · ")]
    repaid = sum_r.(steady, pos_before) - sum_r.(steady, fn a -> pos_of.(a.udfd) end)
    routine = "#{length(steady) - length(risk_rows)} loans changed only through scheduled repayments: principal outstanding down by #{rupees.(repaid)} in total."

    section(info, "Changes since the first upload", :section, [
      table("CUT-OFF #{cut_from} → #{cut_to}: AT A GLANCE", :table, [["Change", "Loans", "Principal outstanding before", "Principal outstanding now"] | glance]),
      # Insights tables print link cells as text, so loans are opened from the task preview (it has Open loan buttons).
      table("LOANS WHOSE RESULT CHANGED (#{length(result_rows)})", :table, [["Loan ID", "Change", "Before", "Now", "What changed", "Reason now"] | (if result_rows == [], do: [["None", "", "", "", "", ""]], else: result_rows)]),
      table("OTHER LOANS WITH CHANGED RISK FIGURES (#{length(risk_rows)})", :table, [["Loan ID", "Status", "Result", "What changed"] | (if risk_rows == [], do: [["None", "", "", ""]], else: risk_rows)] ++ [[routine, "", "", ""]]),
      table("TO OPEN A LOAN", :table, [["Where", "How"], ["Shortlist and final pool (Pool Review)", "Open 'Pool screening preview' and use the Open loan button on the loan's row"]])
    ])
  end

info
