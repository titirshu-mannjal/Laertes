# DA Pool Loan - Loan Review (screening and due diligence)
# Product: DA Pool Loan. Bound to stage(s): Loan Review. Status DRAFT, not run on Dash.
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
# Loan facts: fields MF1 wrote from the tape, entities created with the loan, and the deal limits copied onto the loan
# ---------------------------------------------------------------------------------------------
loan = Dash.Repo.preload(app, [:disbursal_details, :sanction_details])
one = fn
  nil -> nil
  %Ecto.Association.NotLoaded{} -> nil
  l when is_list(l) -> List.first(l)
  rec -> rec
end
field = fn rec, k ->
  if is_nil(rec) do
    nil
  else
    case Map.fetch(rec, k) do
      {:ok, v} -> v
      :error -> Map.get(rec, Atom.to_string(k))
    end
  end
end
parse_date = fn s ->
  case Date.from_iso8601(to_string(s)) do
    {:ok, d} -> d
    _ -> nil
  end
end
months_between = fn d1, d2 -> (d2.year - d1.year) * 12 + (d2.month - d1.month) - if(d2.day < d1.day, do: 1, else: 0) end

dd = one.(Map.get(loan, :disbursal_details))
sd = one.(Map.get(loan, :sanction_details))
lim = fn k -> num.(Map.get(udfd, k)) end
cut = parse_date.(text.("cut_off_date"))
disb = case field.(dd, :disbursal_date) do
  %Date{} = d -> d
  v when is_binary(v) -> parse_date.(v)
  _ -> nil
end
# POS in paise: written by MF1 (pos_paise); the disbursal entity amount is paise too (return_amount divides by 100).
pos_paise = whole.("pos_paise") || (if is_nil(dd) or is_nil(field.(dd, :principal_outstanding)), do: nil, else: round(return_amount.(field.(dd, :principal_outstanding)) * 100))
pos_rs = if is_nil(pos_paise), do: nil, else: pos_paise / 100
tenure = if sd, do: num.(field.(sd, :tenure)), else: nil
secured = if sd, do: field.(sd, :secured), else: nil
cersai_raw = text.("cersai_registration_date")
cersai = parse_date.(cersai_raw)
# The intake blanks a CERSAI date it could not read and records it as an integrity issue; that is missing data, not "not registered".
date_problem = String.contains?(text.("integrity_issues"), "a date does not parse")
# The bulk import does not create the disbursal record, so fall back to the months on book MF1 computed from the tape (same formula).
mob = if is_nil(disb) or is_nil(cut), do: lim.("mob_months"), else: months_between.(disb, cut)
mhp = if is_nil(cersai) or is_nil(cut), do: nil, else: months_between.(cersai, cut)
overdue = num.(Map.get(udfd, "overdue_at_cutoff"))
current_dpd = num.(Map.get(udfd, "current_dpd"))
max_dpd = num.(Map.get(udfd, "max_dpd_since_inception"))
bounces = num.(Map.get(udfd, "bounces_last_12m"))
ltv = num.(Map.get(udfd, "ltv_at_sanction_pct"))
frequency = text.("repayment_frequency")
restructured = String.upcase(text.("restructured"))
fully = String.upcase(text.("fully_disbursed"))
asset = String.downcase(text.("asset_classification"))
kyc = String.downcase(text.("kyc_status"))

# Documents attached by MF1, grouped by the category prefix of the stored file name (<CATEGORY>__<file>). PROVE: client_name as uploaded.
attached = Map.get(app, :attachments) || %{}
attached_names = attached |> Map.values() |> Enum.map(fn a -> to_string(Map.get(a, "client_name") || Map.get(a, :client_name) || "") end)
by_category =
  attached_names
  |> Enum.map(fn n -> if String.contains?(n, "__"), do: n |> String.split("__", parts: 2) |> hd, else: "OTHER" end)
  |> Enum.frequencies()
required_categories = ["APPLICATION", "BORROWER_KYC", "BUSINESS_KYC", "CREDIT", "FINANCIALS", "DISBURSAL", "REPAYMENT"] ++ (if secured == true, do: ["PROPERTY"], else: [])
doc_rows =
  Enum.map(required_categories, fn cat ->
    case Map.get(by_category, cat) do
      nil -> rw.(cat, "No documents", dev, "Send them again with the tape (a correction run of DA Tape and Documents Intake)", "Documents")
      n -> rw.(cat, "#{n} file(s)", pass, "None", "Documents")
    end
  end)
doc_rows = if attached_names == [], do: [rw.("Documents", "No documents attached", dev, "Send them again with the tape (a correction run of DA Tape and Documents Intake)", "Documents") | doc_rows], else: doc_rows

# ---------------------------------------------------------------------------------------------
# Screening rules (Case_Index.xlsx, tab 'Rule set'). {code, severity, name, input missing?, failed?, actual, next step}
# ---------------------------------------------------------------------------------------------
reject_text = "The loan cannot be bought; leave it out"
waive_text = "Credit analyst may include it, with a reason, in the shortlist step of DA Pool Decision"
rules = [
  {"L1", "HARD", "Not overdue at cut-off", is_nil(overdue) or is_nil(lim.("lim_max_overdue_rs")), overdue != nil and lim.("lim_max_overdue_rs") != nil and overdue > lim.("lim_max_overdue_rs"), "overdue Rs #{show.(overdue)}, DPD #{show.(current_dpd)}", reject_text},
  {"L2", "SOFT", "Max DPD since inception within limit", is_nil(max_dpd) or is_nil(lim.("lim_max_dpd_history")), max_dpd != nil and lim.("lim_max_dpd_history") != nil and max_dpd > lim.("lim_max_dpd_history"), "max DPD #{show.(max_dpd)} (limit #{show.(lim.("lim_max_dpd_history"))})", waive_text},
  {"L3", "HARD", "Months from CERSAI registration (secured loans, tenure over 24 months)", is_nil(tenure) or is_nil(secured) or is_nil(lim.("lim_min_mhp_months")) or (tenure > 24 and secured == true and is_nil(mhp)), tenure != nil and tenure > 24 and secured == true and mhp != nil and lim.("lim_min_mhp_months") != nil and mhp < lim.("lim_min_mhp_months"), "#{show.(mhp)} months (minimum #{show.(lim.("lim_min_mhp_months"))})", reject_text},
  {"L3A", "SOFT", "Seasoning: months on book", is_nil(mob) or is_nil(lim.("lim_min_mob_months")), mob != nil and lim.("lim_min_mob_months") != nil and mob < lim.("lim_min_mob_months"), "MOB #{show.(mob)} (minimum #{show.(lim.("lim_min_mob_months"))})", waive_text},
  {"L4", "SOFT", "Original tenure within limit", is_nil(tenure) or is_nil(lim.("lim_max_tenure_months")), tenure != nil and lim.("lim_max_tenure_months") != nil and tenure > lim.("lim_max_tenure_months"), "#{show.(tenure)} months (limit #{show.(lim.("lim_max_tenure_months"))})", waive_text},
  {"L6", "SOFT", "Monthly repayment", frequency == "", frequency != "" and frequency != "Monthly", show.(frequency), waive_text},
  {"L7", "HARD", "Not restructured", restructured not in ["Y", "N"], restructured == "Y", show.(restructured), reject_text},
  {"L8", "HARD", "Standard asset", asset == "", asset != "" and asset != "standard", show.(text.("asset_classification")), reject_text},
  {"L9", "HARD", "KYC verified", kyc == "", kyc != "" and kyc != "verified", show.(text.("kyc_status")), "The loan cannot be bought until KYC is verified"},
  {"L11", "SOFT", "Fully disbursed", fully not in ["Y", "N"], fully == "N", show.(fully), waive_text},
  {"L13", "HARD", "Live loan (POS above zero)", is_nil(pos_paise), pos_paise != nil and pos_paise <= 0, "POS #{inr.(pos_paise)}", reject_text},
  {"S1", "HARD", "Security interest registered on CERSAI", is_nil(secured) or (secured == true and cersai_raw == "" and date_problem), secured == true and cersai_raw == "" and not date_problem, (if secured == false, do: "unsecured loan", else: show.(cersai_raw)), reject_text},
  {"S2", "SOFT", "LTV at sanction within limit (secured loans)", is_nil(secured) or (secured == true and (is_nil(ltv) or is_nil(lim.("lim_max_ltv_pct")))), secured == true and ltv != nil and lim.("lim_max_ltv_pct") != nil and ltv > lim.("lim_max_ltv_pct"), "#{show.(ltv)}% (limit #{show.(lim.("lim_max_ltv_pct"))}%)", waive_text},
  {"BN", "SOFT", "Bounces in last 12 months within limit", is_nil(bounces) or is_nil(lim.("lim_max_bounces_12m")), bounces != nil and lim.("lim_max_bounces_12m") != nil and bounces > lim.("lim_max_bounces_12m"), "#{show.(bounces)} (limit #{show.(lim.("lim_max_bounces_12m"))})", waive_text}
]
rule_row = fn {code, sev, name, missing, failed, actual, next_step} ->
  cond do
    failed -> rw.("#{code} #{name}", actual, (if sev == "HARD", do: fail, else: dev), next_step, "#{if sev == "HARD", do: "Blocking", else: "Waivable"} rule")
    missing -> rw.("#{code} #{name}", "Data missing", inc, "Correct the tape row and reload it", "#{if sev == "HARD", do: "Blocking", else: "Waivable"} rule")
    true -> rw.("#{code} #{name}", actual, pass, "None", "#{if sev == "HARD", do: "Blocking", else: "Waivable"} rule")
  end
end
hard_rows = rules |> Enum.filter(fn {_, sev, _, _, _, _, _} -> sev == "HARD" end) |> Enum.map(rule_row)
soft_rows = rules |> Enum.filter(fn {_, sev, _, _, _, _, _} -> sev == "SOFT" end) |> Enum.map(rule_row)
integrity_list = udfd |> Map.get("integrity_issues") |> to_string() |> String.split("; ", trim: true)
integrity_rows =
  if integrity_list == [],
    do: [rw.("Tape data", "No integrity issues", pass, "None", "Data integrity")],
    else: Enum.map(integrity_list, fn i -> rw.("Tape data", i, inc, "Correct the tape row and reload it", "Data integrity") end)
screening_result = text.("screening_result")

# ---------------------------------------------------------------------------------------------
# Insights: screening result and rules, data integrity, due-diligence outcome, documents
# ---------------------------------------------------------------------------------------------
info = ref_check.(info, "BLOCKING RULES", hard_rows)
info = ref_check.(info, "WAIVABLE RULES", soft_rows)
info = ref_check.(info, "DATA INTEGRITY", integrity_rows)

outcome = text.("dd_outcome")
dd_rows = [
  (case outcome do
    "Pass" -> rw.("Due-diligence outcome", "Pass", pass, "None", "Due diligence")
    "Fail" -> rw.("Due-diligence outcome", "Fail", fail, "The loan is not bought", "Due diligence")
    _ -> rw.("Due-diligence outcome", "Not recorded", inc, "The DD reviewer records the outcome in the DD checklist task", "Due diligence")
  end),
  rw.("Due-diligence remarks", show.(text.("dd_remarks")), noted, "", "Due diligence")
]
info = ref_check.(info, "DUE DILIGENCE", dd_rows)
info = ref_check.(info, "DOCUMENT COMPLETENESS", doc_rows)

result_rows = [rw.("Screening result", show.(screening_result), (case screening_result do
  "ELIGIBLE" -> pass
  "REJECTED_SOFT" -> dev
  "REJECTED_HARD" -> fail
  _ -> inc
end), (case screening_result do
  "ELIGIBLE" -> "Can be shortlisted"
  "REJECTED_SOFT" -> waive_text
  "REJECTED_HARD" -> reject_text
  _ -> "Correct the tape row and reload it"
end), "Intake")]
result_rows =
  if screening_result == "REJECTED_SOFT" and Map.get(app, :status) in ["Shortlisted", "Selected", "Assigned"],
    do: result_rows ++ [rw.("Waiver", "Included with the reason: #{show.(text.("decision_reason"))}", pass, "None", "DA Pool Decision")],
    else: result_rows
info = section(info, "Eligibility", :section, [tbl.("SCREENING RESULT", result_rows), tbl.("BLOCKING RULES (the loan cannot be bought)", hard_rows), tbl.("WAIVABLE RULES (can be included with a reason)", soft_rows), tbl.("DATA INTEGRITY", integrity_rows)])
info = section(info, "Due diligence", :section, [tbl.("DUE DILIGENCE", dd_rows)])
info = summary(info, ["DOCUMENTS", "", [application_attachment_export, "Download", [files]]], :table, [summary_title | doc_rows])

info
