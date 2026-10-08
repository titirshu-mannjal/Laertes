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
docs_expected = if is_nil(loaded), do: nil, else: loaded - (whole.("pool_hard_count") || 0)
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
end

info = pool_screening_results.(info)
info = ref_check.(info, "POOL", pool_rows)
info = ref_check.(info, "DECISION APPROVALS", decision_rows)
info = section(info, "Pool", :section, [tbl.("POOL RECONCILIATION", pool_rows), tbl.("SCREENING FUNNEL", funnel_rows)])
info = section(info, "Decisions", :section, [tbl.("SHORTLIST AND FINAL POOL", decision_rows)])

info
