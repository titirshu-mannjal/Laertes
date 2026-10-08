# DA Deal - Pool Intake Insights
# Product: DA Deal. Bound to stage(s): Pool Intake. Status DRAFT, not run on Dash.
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
status_of = fn rows ->
  failed? =
    Enum.any?(rows, fn row ->
      case Enum.at(row, 2) do
        [_, label] -> label in bad_labels
        _ -> false
      end
    end)
  if failed?, do: :failed, else: :passed
end
# A grouped Insights page: one check per table (reference_check) and the table itself.
tbl = fn title, rows -> table(title, :table, [summary_title | rows]) end

task_of = fn stage, stub -> Dash.Repo.get_by(Dash.Applications.Task, application_id: app.id, stage_name: stage, stub: stub) end
# Approval row for a task: found, checked, and checked by someone other than its maker.
approval_row = fn label, task, ref, missing_hint ->
  cond do
    is_nil(task) -> rw.(label, "Approval task not found", inc, missing_hint, ref)
    task.checked != true -> rw.(label, "Awaiting credit head approval", inc, "Credit head approves the task", ref)
    is_nil(task.checker_id) or task.checker_id == task.maker_id -> rw.(label, "Approved by the preparer, or the approver is not recorded", fail, "A different user must approve", ref)
    true -> rw.(label, "Approved", pass, "None", ref)
  end
end

# ---------------------------------------------------------------------------------------------
# Deal facts: terms approved at Pool Intake, totals written by MF1 and MF2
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
percent_of = fn part, whole_value -> if is_nil(part) or is_nil(whole_value) or whole_value == 0, do: "-", else: "#{Float.round(part * 100 / whole_value, 1)}%" end

funnel_rows =
  [
    rw.("Loans loaded from the tape", "#{show.(loaded)} loans, #{inr.(loaded_pos)}", (if is_nil(loaded), do: inc, else: noted), (if is_nil(loaded), do: "Run MF1 with the tape and documents", else: ""), "MF1"),
    rw.("Eligible", "#{show.(whole.("pool_eligible_count"))} loans, #{inr.(whole.("pool_eligible_pos_paise"))} (#{percent_of.(whole.("pool_eligible_pos_paise"), loaded_pos)} of POS)", noted, "", "Screening"),
    rw.("Rejected, can be waived (soft)", "#{show.(whole.("pool_soft_count"))} loans, #{inr.(whole.("pool_soft_pos_paise"))}", (if (whole.("pool_soft_count") || 0) > 0, do: dev, else: noted), (if (whole.("pool_soft_count") || 0) > 0, do: "Credit analyst decides which to include, with a reason", else: ""), "Screening"),
    rw.("Rejected, cannot be bought (hard)", "#{show.(whole.("pool_hard_count"))} loans, #{inr.(whole.("pool_hard_pos_paise"))}", noted, "", "Screening"),
    rw.("Data missing", "#{show.(whole.("pool_missing_count"))} loans, #{inr.(whole.("pool_missing_pos_paise"))}", (if (whole.("pool_missing_count") || 0) > 0, do: inc, else: noted), (if (whole.("pool_missing_count") || 0) > 0, do: "Correct those tape rows and reload them", else: ""), "Screening")
  ]

# ---------------------------------------------------------------------------------------------
# Insights for Pool Intake: approved terms, what was loaded, screening funnel
# ---------------------------------------------------------------------------------------------
limit_line = fn label, key, unit ->
  v = Map.get(udfd, key)
  if v in [nil, ""], do: rw.(label, "Not set", inc, "Credit analyst sets it in the terms task", "Deal terms"), else: rw.(label, "#{show.(num.(v) || v)}#{unit}", noted, "", "Deal terms")
end
terms_rows = [
  limit_line.("Cut-off date", "cut_off_date", ""),
  limit_line.("Bank share of principal outstanding", "assigned_share_pct", "%"),
  rw.("Originator retains", (if is_nil(share_pct), do: "-", else: "#{show.(Float.round(100 - share_pct, 2))}%"), noted, "Retention rule pending client input (Q15)", "Deal terms"),
  limit_line.("Due-diligence route", "dd_route", ""),
  limit_line.("Max overdue at cut-off (Rs)", "lim_max_overdue_rs", ""),
  limit_line.("Max days past due in history", "lim_max_dpd_history", ""),
  limit_line.("Min months on book", "lim_min_mob_months", ""),
  limit_line.("Min months from CERSAI registration", "lim_min_mhp_months", ""),
  limit_line.("Max original tenure (months)", "lim_max_tenure_months", ""),
  limit_line.("Max LTV at sanction", "lim_max_ltv_pct", "%"),
  limit_line.("Max bounces in 12 months", "lim_max_bounces_12m", ""),
  approval_row.("Terms approval", task_of.("Pool Intake", "deal_terms_limits"), "Deal terms", "Task not found; check the stage configuration")
]
pos_matches = not is_nil(loaded_pos) and not is_nil(declared_pos_rs) and abs(loaded_pos - round(declared_pos_rs * 100)) <= 100
reconciliation_rows = [
  (cond do
    is_nil(loaded) -> rw.("Loans loaded vs declared", "Nothing loaded yet", inc, "Run MF1 with the tape and documents", "Pool reconciliation")
    is_nil(declared_rows) -> rw.("Loans loaded vs declared", "Declared row count missing", inc, "Rerun MF1 with the declared totals", "Pool reconciliation")
    loaded == declared_rows -> rw.("Loans loaded vs declared", "#{loaded} of #{show.(declared_rows)}", pass, "None", "Pool reconciliation")
    true -> rw.("Loans loaded vs declared", "#{loaded} of #{show.(declared_rows)}", fail, "Find the refused rows in the MF1 run and reload them", "Pool reconciliation")
  end),
  (cond do
    is_nil(loaded_pos) -> rw.("POS loaded vs declared", "Nothing loaded yet", inc, "Run MF1 with the tape and documents", "Pool reconciliation")
    is_nil(declared_pos_rs) -> rw.("POS loaded vs declared", "Declared POS missing", inc, "Rerun MF1 with the declared totals", "Pool reconciliation")
    pos_matches -> rw.("POS loaded vs declared", "#{inr.(loaded_pos)} of #{inr.(if declared_pos_rs, do: round(declared_pos_rs * 100), else: nil)}", pass, "None", "Pool reconciliation")
    true -> rw.("POS loaded vs declared", "#{inr.(loaded_pos)} of #{inr.(if declared_pos_rs, do: round(declared_pos_rs * 100), else: nil)}", fail, "Find the refused rows in the MF1 run and reload them", "Pool reconciliation")
  end),
  (cond do
    is_nil(loaded) -> rw.("Loans with documents", "-", inc, "", "Pool reconciliation")
    whole.("pool_docs_loans") == docs_expected -> rw.("Loans with documents", "#{docs_expected} of #{docs_expected} (hard-rejected loans excluded)", pass, "None", "Pool reconciliation")
    true -> rw.("Loans with documents", "#{show.(whole.("pool_docs_loans") || 0)} of #{docs_expected} (hard-rejected loans excluded)", dev, "Reload the missing loans' folders in an MF1 correction run", "Pool reconciliation")
  end)
]

info = reference_check.(info, "DEAL TERMS", status_of.(terms_rows), terms_rows)
info = reference_check.(info, "POOL RECONCILIATION", status_of.(reconciliation_rows), reconciliation_rows)
info = section(info, "Deal terms", :section, [tbl.("DEAL TERMS AND LIMITS", terms_rows)])
info = section(info, "Pool loaded", :section, [tbl.("POOL RECONCILIATION", reconciliation_rows), tbl.("SCREENING FUNNEL", funnel_rows)])

info
