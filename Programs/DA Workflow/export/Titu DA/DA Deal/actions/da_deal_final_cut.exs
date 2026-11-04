# DA Deal - Final Cut Insights (A3)
# Product: DA Deal. Bound to stage: Final Cut (the Executed stage was removed on 8 Oct 2026). Status DRAFT, not run on Dash.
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
# Insights for Final Cut (A3): consideration and approval, agreement and payment, LMS export
# ---------------------------------------------------------------------------------------------
fn_code = text.("final_preview_code")
expected_consideration = if is_nil(share_bp) or is_nil(selected_pos), do: nil, else: div(share_bp * selected_pos + 5_000, 10_000)
agreement_amount = (case num.(Map.get(udfd, "agreement_amount_rs")) do nil -> nil; n -> round(n * 100) end)

consideration_rows = [
  rw.("Selected loans", "#{show.(selected_count)} loans, #{inr.(selected_pos)}", (if (selected_count || 0) > 0, do: pass, else: fail), (if (selected_count || 0) > 0, do: "None", else: "Run DA Pool Decision: Preview final, then Apply final"), "Consideration"),
  (cond do
    is_nil(consideration) or is_nil(expected_consideration) -> rw.("Consideration (#{show.(share_pct)}% of POS)", "Not computed", inc, "Run DA Pool Decision, mode Apply final", "Consideration")
    near.(consideration, expected_consideration, max(selected_count || 0, 1)) -> rw.("Consideration (#{show.(share_pct)}% of POS)", inr.(consideration), pass, "None", "Consideration")
    true -> rw.("Consideration (#{show.(share_pct)}% of POS)", "#{inr.(consideration)} differs from #{inr.(expected_consideration)}", fail, "Run DA Pool Decision, mode Apply final, again", "Consideration")
  end),
  (if fn_code == "",
     do: rw.("Final pool approval", "No final pool previewed", fail, "Run DA Pool Decision, mode Preview final, and get it approved", "Consideration"),
     else: approval_row.("Final pool approval", task_of.("Pool Review", "final_approval_#{fn_code}"), "Consideration", "Credit analyst runs the preview step of DA Pool Decision"))
]
payment_app = Dash.Repo.preload(app, :disbursal_details)
payments =
  case Map.get(payment_app, :disbursal_details) do
    l when is_list(l) -> l
    _ -> []
  end
paid_rows =
  case payments do
    [] -> [rw.("Payment", "Not recorded; required before the LMS export", inc, "Buyer ops records the payment and UTR; the credit head approves", "Payment")]
    [p] ->
      paid = round(return_amount.(Map.get(p, :disbursal_amount)) * 100)
      utr = (Map.get(p, :udfd) || %{}) |> Map.get("UTR Number*") |> to_string() |> String.trim()
      [
        (cond do
          is_nil(consideration) -> rw.("Amount paid", "Consideration not computed yet", inc, "Run DA Pool Decision, mode Apply final", "Payment")
          near.(paid, consideration, 100) -> rw.("Amount paid", "#{inr.(paid)} equals the consideration", pass, "None", "Payment")
          true -> rw.("Amount paid", "#{inr.(paid)} vs consideration #{inr.(consideration)}", fail, "Correct the payment amount", "Payment")
        end),
        (if utr == "", do: rw.("UTR", "Missing", fail, "Record the UTR", "Payment"), else: rw.("UTR", utr, pass, "None", "Payment")),
        approval_row.("Payment approval", task_of.("Final Cut", "consideration_payment"), "Payment", "Task not found; check the stage configuration")
      ]
    many -> [rw.("Payment", "#{length(many)} payment rows", fail, "Keep one payment row for the consideration", "Payment")]
  end
details_missing = Enum.filter([{"execution date", "agreement_execution_date"}, {"stamp reference", "stamp_reference"}, {"day-count basis", "day_count_basis"}, {"appropriation order", "appropriation_order"}], fn {_, k} -> text.(k) == "" end)
agreement_rows = [
  (cond do
    is_nil(agreement_amount) -> rw.("Agreement amount", "Not recorded", inc, "Buyer ops records the executed agreement", "Agreement")
    is_nil(consideration) -> rw.("Agreement amount", "Consideration not computed yet", inc, "Run DA Pool Decision, mode Apply final", "Agreement")
    near.(agreement_amount, consideration, 100) -> rw.("Agreement amount", "#{inr.(agreement_amount)} equals the consideration", pass, "None", "Agreement")
    true -> rw.("Agreement amount", "#{inr.(agreement_amount)} vs consideration #{inr.(consideration)}", fail, "Correct the agreement amount or the pool", "Agreement")
  end),
  (if details_missing == [],
     do: rw.("Agreement details", "Complete", pass, "None", "Agreement"),
     else: rw.("Agreement details", "Missing: #{Enum.join(Enum.map(details_missing, &elem(&1, 0)), ", ")}", inc, "Record them on the agreement form; they go into the LMS export", "Agreement"))
]
export_rows = [
  (cond do
    is_nil(whole.("lms_export_rows")) -> rw.("LMS export", "Not built yet", inc, "Buyer ops runs DA Pool Decision, mode Assign, after the payment is approved", "LMS export")
    whole.("lms_export_rows") == selected_count and whole.("lms_export_pos_paise") == selected_pos -> rw.("LMS export", "v#{show.(whole.("lms_export_version"))}: #{whole.("lms_export_rows")} loans, #{inr.(whole.("lms_export_pos_paise"))}", pass, "Download it and load it into the LMS/CBS", "LMS export")
    true -> rw.("LMS export", "v#{show.(whole.("lms_export_version"))}: #{whole.("lms_export_rows")} loans, #{inr.(whole.("lms_export_pos_paise"))} does not match the selected pool", fail, "Run DA Pool Decision, mode Re-export", "LMS export")
  end)
]
payment_agreement_rows = agreement_rows ++ paid_rows

info = ref_check.(info, "CONSIDERATION", consideration_rows)
info = ref_check.(info, "AGREEMENT AND PAYMENT", payment_agreement_rows)
info = ref_check.(info, "LMS EXPORT", export_rows)
info = section(info, "Pool and consideration", :section, [tbl.("CONSIDERATION", consideration_rows)])
info = section(info, "Agreement and payment", :section, [tbl.("AGREEMENT AND PAYMENT", payment_agreement_rows)])
info = summary(info, ["LMS EXPORT", "", [application_attachment_export, "Download", [files]]], :table, [summary_title | export_rows])

info
