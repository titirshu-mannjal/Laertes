# DA Deal - Pool Review Insights (A2)
# Product: DA Deal. Bound to stage(s): Pool Review. Status DRAFT, not run on Dash.
# Built on B SBL/actions/bre.exs: the preamble below is copied from it unchanged (attachment cleanup l.1-79, return_amount l.98-107,
# to_bool, udf, summary_title, reference_check l.157-209, file collection map l.211-236). The sections after it are written for DA.
# Insights idioms from the same file: table/3 + section/4 (l.4470-4497), reference_check checks, summary/4 with a download button (l.4405).
# PROVE (plan S2): entities and tasks readable on info.application; Task rows via Dash.Repo.get_by; attachment `client_name` stored as uploaded.


################################ BRE LOGIC START #################################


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

# Util functions - TODO - move to code base
# Converts money struct to amount value
return_amount = fn x ->
  case x do
    nil -> 0
    %{amount: val} when is_number(val) -> val/100
    %{amount: val} when is_nil(val) -> 0
    _ -> 0
  end
end

to_bool = fn
  x -> if x not in ["false", nil], do: true, else: false
end

udf = fn
  data ->
    Map.get(data || %{}, :udfd, %{}) || %{}
end

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]

# Enrich the existing check with the first failing summary rule; do not create another check.
reference_check = fn current_info, title, status, rows ->
  failed_row = Enum.find(rows || [], fn row ->
    case Enum.at(row, 2) do
      [_, row_status] when row_status in ["Deviation", "Fail", "Failed", "Incomplete", "Incomplete Data"] -> true
      _ -> false
    end
  end)

  details =
    case {status, failed_row} do
      {:failed, [rule, result, _row_status, next_step | rest]} ->
        policy_reference = List.first(rest) || ""
        %{
          "failure_reason" => "#{rule}: #{result}",
          "impact" => "#{rule} did not meet the configured reference#{if policy_reference != "", do: " (#{policy_reference})", else: ""}.",
          "next_step" => if(is_binary(next_step), do: next_step, else: "Review the related rule and supporting data."),
          "expected" => policy_reference,
          "actual" => result
        }

      {:failed, _} ->
        %{
          "failure_reason" => "One or more rules in this section did not pass.",
          "impact" => "This section requires attention before related work can proceed.",
          "next_step" => "Review the section summary and correct the failing data.",
          "expected" => "All configured rules pass",
          "actual" => "One or more rules did not pass"
        }

      _ ->
        %{
          "impact" => "All configured rules for this section passed.",
          "expected" => "All configured rules pass",
          "actual" => "All configured rules passed"
        }
    end

  check_result = fn _application, _current_user ->
    Map.merge(%{"title" => title, "status" => if(status == :failed, do: "failed", else: "passed"), "required" => true}, details)
  end

  func_check(
    current_info,
    title,
    check_result,
    required: true,
    failure_reason: Map.get(details, "failure_reason"),
    impact: Map.get(details, "impact"),
    next_step: Map.get(details, "next_step")
  )
end


# Define download export type (used by summary download buttons)
application_attachment_export = :file_download
download_text = "Download Attachments"

# FILE COLLECTION MAPS (for download buttons)
# Application-level attachments (same as A UBL bre_summary.exs) — often where KYC docs land for zip export
files = %{}

files =
  Enum.reduce(
    Map.get(info.application || %{}, :attachments) ||
      Map.get(info.application || %{}, "attachments") ||
      %{},
    files,
    fn {key, attachment_item}, acc ->
    path_key =
      Map.get(attachment_item, :s3_path) ||
        Map.get(attachment_item, "s3_path") ||
        key

    attachment_data = %{path_key => attachment_item}

    Map.merge(acc, attachment_data)
  end)


# ---------------------------------------------------------------------------------------------
# DA helpers
# ---------------------------------------------------------------------------------------------
app = info.application
udfd = Map.get(app, :udfd) || Map.get(app, "udfd") || %{}

num = fn
  n when is_integer(n) -> n * 1.0
  n when is_float(n) -> n
  %Decimal{} = d -> Decimal.to_float(d)
  s when is_binary(s) ->
    case Float.parse(String.trim(s)) do
      {f, ""} -> f
      _ -> nil
    end
  _ -> nil
end
text = fn k -> udfd |> Map.get(k) |> to_string() |> String.trim() end
whole = fn k -> case num.(Map.get(udfd, k)) do nil -> nil; n -> round(n) end end

# Rupees from integer paise with Indian digit grouping.
inr = fn
  nil -> "-"
  value ->
    p = round(value)
    sign = if p < 0, do: "-", else: ""
    p = abs(p)
    digits = Integer.to_string(div(p, 100))
    grouped =
      if String.length(digits) <= 3 do
        digits
      else
        {head, tail} = String.split_at(digits, String.length(digits) - 3)
        lead = head |> String.reverse() |> String.graphemes() |> Enum.chunk_every(2) |> Enum.map(&Enum.join/1) |> Enum.join(",") |> String.reverse()
        lead <> "," <> tail
      end
    sign <> "Rs " <> grouped <> "." <> String.pad_leading(Integer.to_string(rem(p, 100)), 2, "0")
end

show = fn
  nil -> "-"
  "" -> "-"
  n when is_number(n) -> if n == Float.round(n * 1.0, 0), do: Integer.to_string(round(n)), else: to_string(n)
  v -> to_string(v)
end

pass = ["badge-success", "Pass"]
dev = ["badge-warning", "Deviation"]
fail = ["badge-error", "Fail"]
inc = ["badge-warning", "Incomplete Data"]
noted = ["badge-info", "Info"]
bad_labels = ["Deviation", "Fail", "Failed", "Incomplete", "Incomplete Data"]

# One row: [rule, result, status badge, next step, reference]
rw = fn name, result, badge, next_step, ref -> [name, result, badge, next_step, ref] end
# One check per table. A Fail row makes the check failed (B SBL reference_check, which shows reason and next step). Rows that are only waivable
# (Deviation) or not done yet (Incomplete Data) make it a warning, written with the documented check/4.
ref_check = fn current_info, title, rows ->
  labels = Enum.map(rows, fn row -> case Enum.at(row, 2) do [_, label] -> label; _ -> "" end end)
  cond do
    Enum.any?(labels, &(&1 in ["Fail", "Failed"])) ->
      reference_check.(current_info, title, :failed, rows)

    Enum.any?(labels, &(&1 in ["Deviation", "Incomplete", "Incomplete Data"])) ->
      row = Enum.find(rows, fn r -> case Enum.at(r, 2) do [_, label] -> label in bad_labels; _ -> false end end)
      [rule, result, _badge, next_step | _] = row
      check(current_info, title, :warning, required: true, failure_reason: "#{rule}: #{result}", next_step: next_step)

    true ->
      reference_check.(current_info, title, :passed, rows)
  end
end
# A grouped Insights page: one check per table (reference_check) and the table itself.
tbl = fn title, rows -> table(title, :table, [summary_title | rows]) end

task_of = fn stage, stub -> Dash.Repo.get_by(Dash.Applications.Task, application_id: app.id, stage_name: stage, stub: stub) end
# TEST ONLY (8 Oct 2026, user decision): one user holds da_task_manager as maker and checker. Set to false before the demo.
allow_self_approval = true
# Approval row for a task: found, checked, and checked by someone other than its maker.
approval_row = fn label, task, ref, missing_hint ->
  cond do
    is_nil(task) -> rw.(label, "Approval task not found", inc, missing_hint, ref)
    task.checked != true -> rw.(label, "Awaiting credit head approval", inc, "Credit head approves the task", ref)
    is_nil(task.checker_id) or (not allow_self_approval and task.checker_id == task.maker_id) -> rw.(label, "Approved by the preparer, or the approver is not recorded", fail, "A different user must approve", ref)
    true -> rw.(label, "Approved", pass, "None", ref)
  end
end

# ---------------------------------------------------------------------------------------------
# Deal facts: the terms approved at Pool Intake and the totals written by MF1 and MF2 (an action reads one application only)
# ---------------------------------------------------------------------------------------------
share_pct = num.(Map.get(udfd, "assigned_share_pct"))
share_bp = if is_nil(share_pct), do: nil, else: round(share_pct * 100)
loaded = whole.("pool_loaded_count")
loaded_pos = whole.("pool_loaded_pos_paise")
declared_rows = whole.("pool_rows_declared")
declared_pos_rs = num.(Map.get(udfd, "pool_pos_declared_rs"))
selected_count = whole.("selected_count")
selected_pos = whole.("selected_pos_paise")
consideration = whole.("consideration_paise")
# Loans that need documents = every loan that is not hard-rejected (eligible + soft + data missing); counted directly, because
# after a refresh "loaded minus hard" no longer adds up (a loan dropped from the tape is hard-rejected but not loaded).
docs_expected = (whole.("pool_eligible_count") || 0) + (whole.("pool_soft_count") || 0) + (whole.("pool_missing_count") || 0)
near = fn a, b, tolerance -> not is_nil(a) and not is_nil(b) and abs(a - b) <= tolerance end
percent_of = fn part, whole_value -> if is_nil(part) or is_nil(whole_value) or whole_value == 0, do: "-", else: "#{Float.round(part * 100 / whole_value, 1)}%" end

# ---------------------------------------------------------------------------------------------
# Insights for Pool Review (A2): is the pool what was declared, how did screening go, what has been proposed and approved
# ---------------------------------------------------------------------------------------------
pos_matches = not is_nil(loaded_pos) and not is_nil(declared_pos_rs) and abs(loaded_pos - round(declared_pos_rs * 100)) <= 100
sl_code = text.("shortlist_preview_code")
fn_code = text.("final_preview_code")

pool_rows = [
  approval_row.("Deal terms approved", task_of.("Pool Intake", "deal_terms_limits"), "Deal terms", "Task not found; check the stage configuration"),
  (cond do
    is_nil(loaded) -> rw.("Loans loaded vs declared", "Nothing loaded yet", inc, "Run DA Tape and Documents Intake", "Pool")
    is_nil(declared_rows) -> rw.("Loans loaded vs declared", "Declared row count missing", inc, "Run DA Tape and Documents Intake again with the totals", "Pool")
    loaded == declared_rows -> rw.("Loans loaded vs declared", "#{loaded} of #{declared_rows}", pass, "None", "Pool")
    true -> rw.("Loans loaded vs declared", "#{loaded} of #{declared_rows}", fail, "Find the refused rows in the intake run and load them again", "Pool")
  end),
  (cond do
    is_nil(loaded_pos) -> rw.("POS loaded vs declared", "Nothing loaded yet", inc, "Run DA Tape and Documents Intake", "Pool")
    is_nil(declared_pos_rs) -> rw.("POS loaded vs declared", "Declared POS missing", inc, "Run DA Tape and Documents Intake again with the totals", "Pool")
    pos_matches -> rw.("POS loaded vs declared", inr.(loaded_pos), pass, "None", "Pool")
    true -> rw.("POS loaded vs declared", "#{inr.(loaded_pos)} vs declared #{inr.(round(declared_pos_rs * 100))}", fail, "Find the refused rows in the intake run and load them again", "Pool")
  end),
  (cond do
    is_nil(loaded) -> rw.("Loans with documents", "-", inc, "", "Pool")
    whole.("pool_docs_loans") == docs_expected -> rw.("Loans with documents", "#{docs_expected} of #{docs_expected} (hard-rejected loans excluded)", pass, "None", "Pool")
    true -> rw.("Loans with documents", "#{show.(whole.("pool_docs_loans") || 0)} of #{docs_expected} (hard-rejected loans excluded)", dev, "Send the missing loans' folders again (a correction run of DA Tape and Documents Intake)", "Pool")
  end)
]
funnel_rows = [
  rw.("Eligible", "#{show.(whole.("pool_eligible_count"))} loans, #{inr.(whole.("pool_eligible_pos_paise"))} (#{percent_of.(whole.("pool_eligible_pos_paise"), loaded_pos)} of POS)", noted, "", "Screening"),
  rw.("Rejected, can be waived (soft)", "#{show.(whole.("pool_soft_count"))} loans, #{inr.(whole.("pool_soft_pos_paise"))}", (if (whole.("pool_soft_count") || 0) > 0, do: dev, else: noted), (if (whole.("pool_soft_count") || 0) > 0, do: "Credit analyst decides which to include, with a reason", else: ""), "Screening"),
  rw.("Rejected, cannot be bought (hard)", "#{show.(whole.("pool_hard_count"))} loans, #{inr.(whole.("pool_hard_pos_paise"))}", noted, "", "Screening"),
  rw.("Data missing", "#{show.(whole.("pool_missing_count"))} loans, #{inr.(whole.("pool_missing_pos_paise"))}", (if (whole.("pool_missing_count") || 0) > 0, do: inc, else: noted), (if (whole.("pool_missing_count") || 0) > 0, do: "Correct those tape rows and reload them", else: ""), "Screening")
]
decision_rows = [
  (if sl_code == "",
     do: rw.("Shortlist", "#{show.(whole.("shortlisted_count"))} shortlisted; no proposal yet", noted, "Credit analyst runs DA Pool Decision, mode Preview shortlist", "Shortlist"),
     else: approval_row.("Shortlist approval (code #{sl_code}, #{show.(whole.("shortlist_preview_count"))} loans, #{inr.(whole.("shortlist_preview_pos_paise"))})", task_of.("Pool Review", "shortlist_approval_#{sl_code}"), "Shortlist", "Credit analyst runs the preview step of DA Pool Decision")),
  (if fn_code == "",
     do: rw.("Final pool", "#{show.(selected_count)} selected; no proposal yet", noted, "Credit analyst runs DA Pool Decision, mode Preview final", "Final pool"),
     else: approval_row.("Final pool approval (code #{fn_code}, #{show.(whole.("final_preview_count"))} loans, #{inr.(whole.("final_preview_pos_paise"))})", task_of.("Pool Review", "final_approval_#{fn_code}"), "Final pool", "Credit analyst runs the preview step of DA Pool Decision"))
]

# Pool screening results (same code as da_deal_pool_results.exs, which serves Pool Intake). Wrapped in a function so its names
# stay local; one script per stage, because Dash chains a stage's scripts and joins their outputs (two scripts showed sections twice).
pool_screening_results = fn info ->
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
end

info = pool_screening_results.(info)
info = ref_check.(info, "POOL", pool_rows)
info = ref_check.(info, "DECISION APPROVALS", decision_rows)
info = section(info, "Pool", :section, [tbl.("POOL RECONCILIATION", pool_rows), tbl.("SCREENING FUNNEL", funnel_rows)])
info = section(info, "Decisions", :section, [tbl.("SHORTLIST AND FINAL POOL", decision_rows)])

info
