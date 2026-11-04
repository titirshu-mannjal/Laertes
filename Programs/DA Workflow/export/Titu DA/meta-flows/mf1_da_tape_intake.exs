# MetaFlow "DA Tape and Documents Intake" (MF1). Tape and documents arrive together in one run. One copy serves every originator: the
# originator is read from the Deal. Status: DRAFT, no runtime proof.
#
# Base: meta-flows/csv_application_creation/demo_v2_test_secured_bulk_application_creation.exs (CSV precedent).
# Kept from the precedent: inputs/csv_config/workflow_config/orchestrator bindings, inspect_csv -> create_case_<n> -> summarize steps,
# CSVExtractor.inspect_csv / create_case / summarize_cases, StepSummary.terminal_result, the `application_template` /
# `payload_template` mechanism, and the `with_render` / `list` render helpers (Borrower row removed, plan s7.4 "Renders").
# Executor: Dash.Automation.Workflows.DAGExecutor, as in every MetaFlow that completes on dash.mannjal.com (EPL bulk application, DemoV2 bulk creation, CRM imports).
# Executors.DAG stalled after inspect_csv on 8 Oct 2026: the row steps generated from the CSV were never scheduled.
#
# Deployment: the two product ids are set from STATUS.md (verify per instance); they appear in the template and in the config function.
#
# PROVE items (plan s4): S3a/b load + compute, S3c disbursal_details / property_info creation via payload template,
# S3d 1,000 rows, S3e duplicate lender_unique_id, S4a status write on another application, `get_current_stage` on a listed application,
# `@input.(["computed", ...])` reads from the modified workflow inputs, Money unit.
# UNVERIFIED in this repository: the exact shape of a `row_entry` returned by CSVExtractor.inspect_csv (no contract is captured).
# All reads of tape values go through the single accessor `col` below. S3 must confirm it with get_meta_flow_run_debug.
#
# Originator validation is not part of this program (decision 6 Oct 2026).

# Deal dropdown: the live list of active DA Deals, newest first, built each time this file is saved. Between saves the DA Deal
# "Application Creation" action (actions/deal/da_deal_on_create.exs) refreshes the list when a Deal is created, so nobody
# types a Deal ID (user requirement, 9 Oct 2026).
deal_options =
  case Dash.Applications.list_applications(%{filters: [%{field: :status, op: :==, value: "Active"}], page_size: 1000}) do
    {:ok, {apps, _}} ->
      apps
      |> Enum.filter(fn a -> to_string(a.product_id) == "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b" and a.archived != true end)
      |> Enum.sort_by(fn a -> to_string(a.inserted_at) end, :desc)
      |> Enum.map(fn a -> to_string(a.lender_unique_id) end)
    _ -> []
  end
deal_options = if deal_options == [], do: ["(no DA Deal yet)"], else: deal_options

inputs = [
  [:form, "deal", "Deal", [["deal_code", "Deal", ["options", deal_options]]]],
  [:form, "tape", "Tape", [["files", "Pool tape CSV", "files"]]],
  [:form, "docs", "Documents", [["files", "Loan documents ZIP", "files"]]]
]

# MetaFlow run roles (spec-meta_flow.json run_permissions); bound through metaflow_user_roles by the instance admin.
# DA Program Map: buyer ops runs MF1 (task D-T4).
roles = [["buyer_ops", ["view", "create", "retry", "cancel"]]]

# Every tape-derived string and every computed value is printed from the strings-only `computed` map (plan s7.3 "Escaping").
# Values are pre-escaped with Jason, so they sit inside the template's existing quotes.
# Dash requires primary_borrower_phone_number on every application. The DA tape carries no borrower contact data and the
# buyer does not need it, so a fixed placeholder is stored (run of 8 Oct 2026: "primary_borrower_phone_number is required").
# Loans are created already past "Application Creation" (an empty system stage), so they open on Loan Review from the start
# (user requirement, 8 Oct 2026; Dash accepted completed_stage/stages_meta at creation on a test loan).
application_template = ~S"""
{
  "product_id": "34186813-79d8-4e83-a4ae-42492b60f5b6",
  "lender_unique_id": "<%= @input.(["computed", "lender_unique_id"]) %>",
  "status": "<%= @input.(["computed", "status"]) %>",
  "completed_stage": "Application Creation",
  "stages_meta": {
    "Application Creation": {
      "user": "DA Tape and Documents Intake",
      "timestamp": "<%= @input.(["computed", "created_ts"]) %>",
      "application_status": "<%= @input.(["computed", "status"]) %>"
    }
  },
  "priority": "Medium",
  "primary_borrower": "<%= @input.(["computed", "borrower_name"]) %>",
  "primary_borrower_phone_number": "0000000000",
  "branch_name": "<%= @input.(["computed", "branch_name"]) %>",
  "udfd": {
    "deal_code": "<%= @input.(["computed", "deal_code"]) %>",
    "orig_loan_id": "<%= @input.(["computed", "orig_loan_id"]) %>",
    "cut_off_date": "<%= @input.(["computed", "cut_off_date"]) %>",
    "assigned_share_pct": "<%= @input.(["computed", "assigned_share_pct"]) %>",
    "lim_min_mob_months": "<%= @input.(["computed", "lim_min_mob_months"]) %>",
    "lim_max_overdue_rs": "<%= @input.(["computed", "lim_max_overdue_rs"]) %>",
    "lim_max_dpd_history": "<%= @input.(["computed", "lim_max_dpd_history"]) %>",
    "lim_max_bounces_12m": "<%= @input.(["computed", "lim_max_bounces_12m"]) %>",
    "lim_min_mhp_months": "<%= @input.(["computed", "lim_min_mhp_months"]) %>",
    "lim_max_tenure_months": "<%= @input.(["computed", "lim_max_tenure_months"]) %>",
    "lim_max_ltv_pct": "<%= @input.(["computed", "lim_max_ltv_pct"]) %>",
    "mob_months": "<%= @input.(["computed", "mob_months"]) %>",
    "screening_result": "<%= @input.(["computed", "screening_result"]) %>",
    "added_at_refresh": "<%= @input.(["computed", "added_at_refresh"]) %>",
    "secured": "<%= @input.(["computed", "secured_bool"]) %>",
    "tenure_months": "<%= @input.(["computed", "tenure_months"]) %>",
    "pos_at_cutoff": "<%= @input.(["computed", "pos_at_cutoff"]) %>",
    "sanctioned_amount": "<%= @input.(["computed", "sanctioned_amount"]) %>",
    "roi_pct": "<%= @input.(["computed", "roi_pct"]) %>",
    "emi": "<%= @input.(["computed", "emi"]) %>",
    "loan_type": "<%= @input.(["computed", "loan_type_mapped"]) %>",
    "state": "<%= @input.(["computed", "state"]) %>",
    "district": "<%= @input.(["computed", "district"]) %>",
    "bureau_name": "<%= @input.(["computed", "credit_bureau"]) %>",
    "bureau_score": "<%= @input.(["computed", "bureau_score"]) %>",
    "dd_suggested": "<%= @input.(["computed", "dd_suggested"]) %>",
    "dd_outcome": "<%= @input.(["computed", "dd_suggested"]) %>",
    "pos_paise": "<%= @input.(["computed", "pos_paise"]) %>",
    "current_dpd": "<%= @input.(["computed", "current_dpd"]) %>",
    "restructured": "<%= @input.(["computed", "restructured"]) %>",
    "asset_classification": "<%= @input.(["computed", "asset_classification"]) %>",
    "kyc_status": "<%= @input.(["computed", "kyc_status"]) %>",
    "fully_disbursed": "<%= @input.(["computed", "fully_disbursed"]) %>",
    "ltv_at_sanction_pct": "<%= @input.(["computed", "ltv_at_sanction_pct"]) %>",
    "case_folder": "<%= @input.(["computed", "case_folder"]) %>",
    "integrity_issues": "<%= @input.(["computed", "integrity_issues"]) %>",
    "failed_rules": "<%= @input.(["computed", "failed_rules"]) %>",
    "fail_reasons": "<%= @input.(["computed", "fail_reasons"]) %>",
    "overdue_at_cutoff": "<%= @input.(["computed", "overdue_at_cutoff"]) %>",
    "max_dpd_since_inception": "<%= @input.(["computed", "max_dpd_since_inception"]) %>",
    "bounces_last_12m": "<%= @input.(["computed", "bounces_last_12m"]) %>",
    "collection_mode": "<%= @input.(["computed", "collection_mode"]) %>",
    "first_repayment_date": "<%= @input.(["computed", "first_repayment_date"]) %>",
    "cersai_registration_date": "<%= @input.(["computed", "cersai_registration_date"]) %>",
    "next_due_date": "<%= @input.(["computed", "next_due_date"]) %>",
    "repayment_frequency": "<%= @input.(["computed", "repayment_frequency"]) %>"
  }
}
"""

# Kept: only the plan s5.4 mappings. Deleted from the precedent: phone, mobile, email, PAN, the KYC block, addresses other than
# state/district/pincode, residence attributes, permanent address and everything unrelated to a pool loan.
payload_template = ~S"""
{
  "sanction_details": {
    "loan_amount": "<%= @input.(["computed", "sanctioned_amount"]) %>",
    "rate_of_interest": "<%= @input.(["computed", "roi_pct"]) %>",
    "tenure": "<%= @input.(["computed", "tenure_months"]) %>",
    "tenure_type": "Months",
    "installment": "<%= @input.(["computed", "emi"]) %>",
    "secured": "<%= @input.(["computed", "secured_bool"]) %>",
    "loan_type": "<%= @input.(["computed", "loan_type_mapped"]) %>"
  },
  "disbursal_details": [
    {
      "disbursal_date": "<%= @input.(["computed", "disbursal_date"]) %>",
      "principal_outstanding": "<%= @input.(["computed", "pos_at_cutoff"]) %>"
    }
  ],
  "property_info": [
    {
      "final_collateral_value": "<%= @input.(["computed", "collateral_value"]) %>"
    }
  ],
  "sole_proprietorships": [
    {
      "name": "<%= @input.(["computed", "borrower_name"]) %>",
      "applicant_type": "Applicant",
      "current_address": {
        "state": "<%= @input.(["computed", "state"]) %>",
        "district": "<%= @input.(["computed", "district"]) %>",
        "pincode": "<%= @input.(["computed", "pincode"]) %>"
      },
      "sole_proprietorship_credit_info": [
        {
          "credit_bureau": "<%= @input.(["computed", "credit_bureau"]) %>",
          "credit_score": "<%= @input.(["computed", "bureau_score"]) %>"
        }
      ]
    }
  ]
}
"""

csv_config = %{
  csv_path: ["tape", "files"],
  required_columns: [
    "loan_id", "borrower_name", "sanctioned_amount", "roi_pct", "tenure_months", "emi", "secured", "loan_type",
    "disbursal_date", "pos_at_cutoff", "collateral_value", "state", "district", "pincode", "bureau_name", "bureau_score",
    "overdue_at_cutoff", "max_dpd_since_inception", "bounces_last_12m", "collection_mode", "first_repayment_date",
    "cersai_registration_date", "next_due_date", "repayment_frequency",
    "cutoff_date", "current_dpd", "restructured", "asset_classification", "kyc_status", "fully_disbursed", "ltv_at_sanction_pct", "case_folder"
  ],
  application_template: application_template,
  payload_template: payload_template
}

# Helpers are spliced into each step body (EPL pattern: unquote(workbook_xml_helpers_ast)) instead of being bound once in the
# executor pass. Bound once, each eval-created fn carried every earlier fn in its environment; copying the 20 parallel row
# steps into their own processes duplicated that chain and crashed the Dash node (8 Oct 2026).
mf1_helpers_ast =
  quote do
      text = fn
        nil -> "n/a"
        value when is_binary(value) -> value
        value -> to_string(value)
      end

      short_id = fn
        value when is_binary(value) -> String.slice(value, 0, 8)
        value -> text.(value)
      end

      application_link = fn
        value when is_binary(value) and value != "" ->
          ["button_link", short_id.(value), "/products/#{product_id}/applications/#{value}"]

        _value ->
          "n/a"
      end

      list = fn title, rows -> ["list", [title, rows]] end

      normalize_result = fn
        result when is_map(result) -> result
        reason -> %{"status" => "failed", "error" => inspect(reason)}
      end

      with_render = fn result, render ->
        result
        |> normalize_result.()
        |> Map.put("render_component", render)
      end

      csv_inspect_render = fn result ->
        list.("Pool Tape Inspection", [
          ["CSV", get_in(result, ["csv", "filename"]) || "n/a"],
          ["Rows", Map.get(result, "row_count", 0)],
          ["Result", Map.get(result, "reason") || "ok"]
        ])
      end

      # Borrower row removed (plan s7.4 "Renders"): Loan ID and result only.
      case_row_render = fn result ->
        status = Map.get(result, "status") || "completed"
        rows = [
          ["Row", Map.get(result, "row_number") || "n/a"],
          ["Loan ID", Map.get(result, "loan_id") || "n/a"],
          ["Result", status],
          ["Application", application_link.(Map.get(result, "application_id"))]
        ]
        rows = if status == "failed", do: rows ++ [["Error", Map.get(result, "error") || "n/a"]], else: rows
        list.("Pool Loan", rows)
      end

      case_summary_render = fn summary ->
        list.("Pool Tape Summary", [
          ["Rows", Map.get(summary, "total", 0)],
          ["Succeeded", Map.get(summary, "succeeded", 0)],
          ["Failed", Map.get(summary, "failed", 0)],
          ["Document folders matched", Map.get(summary, "docs_matched", 0)],
          ["Document files attached", Map.get(summary, "docs_files_attached", 0)],
          ["Document issues", Map.get(summary, "docs_issue_text") || "none"]
        ])
      end

      # ---- helpers -------------------------------------------------------------------------------------
      # UNVERIFIED row shape: tries the documented row_entry first as a map of header => value, then nested maps.
      col = fn
        row_entry, name when is_map(row_entry) ->
          candidates = [row_entry, Map.get(row_entry, "row"), Map.get(row_entry, "values"), Map.get(row_entry, "columns")]
          value =
            Enum.find_value(candidates, fn
              m when is_map(m) -> Map.get(m, name)
              _ -> nil
            end)
          if is_nil(value), do: "", else: value |> to_string() |> String.trim()

        _row_entry, _name ->
          ""
      end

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

      # Accepts YYYY-MM-DD, also with a time suffix such as "2024-11-12 00:00:00" (common from Excel).
      parse_date = fn s ->
        case Date.from_iso8601(s |> to_string() |> String.trim() |> String.slice(0, 10)) do
          {:ok, d} -> d
          _ -> nil
        end
      end

      # Whole numbers only (tenure, pincode, bureau score are integer fields): "72" and "72.0" give "72"; "72.5" and "abc" give "".
      int_text = fn v ->
        case num.(v) do
          n when is_float(n) -> if n == Float.round(n, 0), do: Integer.to_string(round(n)), else: ""
          _ -> ""
        end
      end

      # Approved by someone other than the person who prepared the task (same rule as the decision MetaFlow).
      # TEST ONLY (8 Oct 2026, user decision): one user holds da_task_manager as maker and checker. Set to false before the demo to restore four-eyes approval.
      allow_self_approval = true
      approved = fn task -> not is_nil(task) and task.checked == true and not is_nil(task.checker_id) and (allow_self_approval or task.checker_id != task.maker_id) end

      jenc = fn v -> v |> to_string() |> Jason.encode!() |> String.slice(1..-2//1) end

      # Other deals of this originator (same branch, not cancelled, not this one). The loan key is "<deal code>-<loan id>", so no deal numbering is needed.
      # The originator's loans share its branch, so the list is large; if it reaches the page limit the check would be blind, so the run refuses.
      other_deals = fn orig, this_id ->
        # Deals only: loans never carry status "Active", so a 1,000-loan book does not exhaust this listing.
        case Dash.Applications.list_applications(%{filters: [%{field: :branch_name, op: :==, value: orig}, %{field: :status, op: :==, value: "Active"}], page_size: 1000}) do
          {:ok, {apps, _meta}} ->
            if length(apps) >= 1000 do
              :too_many
            else
              apps
              |> Enum.filter(fn a ->
                to_string(a.product_id) == deal_product_id and a.archived == false and to_string(a.id) != to_string(this_id) and
                  (Map.get(a, :status) || Map.get(a, "status")) != "Cancelled"
              end)
              |> Enum.map(fn a -> a.lender_unique_id end)
            end

          _ ->
            :error
        end
      end

      udfd_of = fn rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{} end

      # One key lookup: exactly one non-archived match in the given product (plan s7.4 load_deal steps 1-2).
      lookup = fn key, prod ->
        case Dash.Applications.list_applications(%{filters: [%{field: :lender_unique_id, op: :==, value: key}], page_size: 100}) do
          {:ok, {apps, _meta}} ->
            matches = Enum.filter(apps, fn a -> to_string(a.product_id) == prod and a.archived == false end)
            case matches do
              [one] -> {:ok, one}
              [] -> :none
              many -> {:error, "#{length(many)} matches for #{key}"}
            end

          other ->
            {:error, "lookup failed: #{inspect(other)}"}
        end
      end

      merge_udfd = fn rec, changes, extra ->
        merged = Map.merge(udfd_of.(rec), changes)
        Dash.Repo.update(Ecto.Changeset.change(rec, Map.merge(%{udfd: merged}, extra)))
      end

      # Run lock (plan s7.4 step 4). Not atomic; the residual race is recorded.
      take_lock = fn deal, run_id ->
        now = DateTime.utc_now()
        current = Map.get(udfd_of.(deal), "mf_run_lock")
        held_by_other =
          case String.split(to_string(current || ""), "|", parts: 2) do
            [other_run, ts] when other_run != "" and other_run != run_id ->
              case DateTime.from_iso8601(ts) do
                {:ok, at, _} -> DateTime.diff(now, at, :second) < lock_ttl_minutes * 60
                _ -> false
              end
            _ -> false
          end
        if held_by_other do
          {:error, "Another run is working on this deal. Wait for it to finish; a run that got stuck frees the deal after 30 minutes."}
        else
          case merge_udfd.(deal, %{"mf_run_lock" => "#{run_id}|#{DateTime.to_iso8601(now)}"}, %{}) do
            {:ok, d} -> {:ok, d}
            _ -> {:error, "Could not reserve the deal for this run. Try again."}
          end
        end
      end

      release_lock = fn deal_id ->
        case deal_id do
          nil -> :ok
          id -> merge_udfd.(Dash.Applications.get_application!(id), %{"mf_run_lock" => ""}, %{})
        end
      end

      states = [
        "andhra pradesh", "arunachal pradesh", "assam", "bihar", "chhattisgarh", "goa", "gujarat", "haryana", "himachal pradesh",
        "jharkhand", "karnataka", "kerala", "madhya pradesh", "maharashtra", "manipur", "meghalaya", "mizoram", "nagaland", "odisha",
        "punjab", "rajasthan", "sikkim", "tamil nadu", "telangana", "tripura", "uttar pradesh", "uttarakhand", "west bengal",
        "andaman and nicobar islands", "chandigarh", "dadra and nagar haveli and daman and diu", "delhi", "jammu and kashmir",
        "ladakh", "lakshadweep", "puducherry", "jammu & kashmir", "andaman & nicobar islands", "orissa", "pondicherry", "nct of delhi", "dadra & nagar haveli and daman & diu"
      ]
      loan_types = %{"home" => "Home", "lap" => "LAP", "bl" => "BL", "pl" => "PL"}
      bureaus = %{"cibil" => "CIBIL", "equifax" => "Equifax", "crif" => "CRIF", "experian" => "Experian", "crif high mark" => "CRIF"}

      # ---- steps ---------------------------------------------------------------------------------------
      # Application Creation is an empty system stage: move a created loan on to Loan Review so its Insights run there.
      # Same update as the working 'stage movement EPL' MetaFlow (NetworkUtils.update_version + completed_stage/stages_meta);
      # Approved by the user on 8 Oct 2026. The Loan Review stage action is then run explicitly (see below).
      advance_loan = fn application_id ->
        try do
          app = Dash.Applications.get_application!(application_id)
          first = to_string(Dash.Applications.get_current_stage(app))
          if first == "Application Creation" do
            Dash.NetworkUtils.update_version(
              fn current_product ->
                current = Dash.Applications.get_application!(application_id)
                timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
                meta = %{"user" => "DA Tape and Documents Intake", "timestamp" => timestamp, "application_status" => current.status,
                  "user_meta" => %{"name" => "DA Tape and Documents Intake", "email" => "", "id" => nil, "mobile" => "", "organisation" => "Mannjal"}}
                stages_meta = if is_map(current.stages_meta), do: current.stages_meta, else: %{}
                stages_meta = Map.put(stages_meta, "Application Creation", meta)
                Dash.Applications.change_application(current, %{"completed_stage" => "Application Creation", "stages_meta" => stages_meta, "version" => current_product.version})
                |> Ecto.Changeset.put_change(:completed_stage, "Application Creation")
                |> Ecto.Changeset.put_change(:stages_meta, stages_meta)
                |> Dash.Applications.update_application()
              end,
              pool_product_id,
              :application_only
            )
          end
          now = to_string(Dash.Applications.get_current_stage(Dash.Applications.get_application!(application_id)))
          # The direct stage update does not run the stage action, so run the Loan Review action here (Insights, and the loan
          # opens on Loan Review). Dash.Automation.Runner.run/2 with (application_id, stage); tested on a DA test loan 8 Oct 2026.
          cond do
            now != "Loan Review" -> {:error, "still in #{now}"}
            true ->
              case Dash.Automation.Runner.run(application_id, "Loan Review") do
                {:ok, _} -> :ok
                other -> {:error, "moved, but the Loan Review checks did not run: #{inspect(other) |> String.slice(0, 120)}"}
              end
          end
        rescue
          e -> {:error, Exception.message(e)}
        end
      end

      cleanup_zip = fn
        %{"workspace" => workspace} when is_binary(workspace) ->
          root = Path.expand(Path.join(System.tmp_dir!(), "dash_zip_package"))
          expanded = Path.expand(workspace)
          if String.starts_with?(expanded <> "/", root <> "/"), do: File.rm_rf(expanded)
          :ok
        _ -> :ok
      end

      # Documents arrive with the tape in the same run. Layout of the pack: <wrapper>/CASE_nn_LNxxxxx_<tag>/<CATEGORY>/<file>, plus
      # 00_POOL_FILES and 00_README.pdf (ignored). A folder belongs to the loan whose tape row has that `case_folder` (else that loan_id).
      # Reference: ardent_crm_import_workflow.updated.exs (ZipPackage.inspect, MaterializedFileUploader.upload) and
      # B SBL/Sarvam Workflow/cam_pdf_extraction_workflow.exs l.1419-1490 (attachment merge).
  end

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, workflow_state, _application ->
      csv_config = unquote(Macro.escape(csv_config))
      deal_product_id = "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b"
      pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
      lock_ttl_minutes = 30
      inspect_result = get_in(workflow_state || %{}, ["steps", "inspect_csv", "result"]) || %{}
      rows = Map.get(inspect_result, "rows", [])
      product_id = pool_product_id
      # DIAGNOSTIC (8 Oct 2026, remove once loans load): one log line per executor pass; read with get_recent_logs query "DA MF1".
      :logger.warning("DA MF1 pass: rows=#{length(rows)} steps_done=#{inspect(Map.keys(Map.get(workflow_state || %{}, "steps", %{})))}")

      load_deal_step = [
        "load_deal",
        "Load Deal",
        [[]],
        fn wi, _step_results, _message, ctx ->
          unquote(mf1_helpers_ast)
          refuse = fn reason -> {:failed, %{"ok" => false, "reason" => reason, "render_component" => list.("Deal check", [["Refused", reason]])}} end
          deal_code = get_in(wi, ["deal", "deal_code"]) |> to_string() |> String.trim()

          with {:deal, {:ok, deal}} <- {:deal, lookup.(deal_code, deal_product_id)} do
            udfd = udfd_of.(deal)
            stage = Dash.Applications.get_current_stage(deal)
            # First load = the deal has no loans yet, whatever its stage (the deal may already have been moved on after the terms approval).
            first_load = to_string(Map.get(udfd, "loan_keys") || "") |> String.trim() == ""
            policy_task = Dash.Repo.get_by(Dash.Applications.Task, application_id: deal.id, stage_name: "Pool Intake", stub: "deal_terms_limits")
            orig = to_string(deal.branch_name)
            others = other_deals.(orig, deal.id)
            share = num.(Map.get(udfd, "assigned_share_pct"))
            limit_labels = [
              {"lim_min_mob_months", "minimum months on book"}, {"lim_max_overdue_rs", "maximum overdue"}, {"lim_max_dpd_history", "maximum days past due"},
              {"lim_max_bounces_12m", "maximum bounces"}, {"lim_min_mhp_months", "minimum months from CERSAI registration"},
              {"lim_max_tenure_months", "maximum tenure"}, {"lim_max_ltv_pct", "maximum LTV"}
            ]
            terms_problem =
              cond do
                is_nil(parse_date.(Map.get(udfd, "cut_off_date"))) -> "the cut-off date is missing or not a date"
                is_nil(share) or share <= 0 or share > 100 or share != Float.round(share, 2) -> "the bank share must be above 0 and at most 100, with at most two decimals"
                true ->
                  missing = for {k, label} <- limit_labels, is_nil(num.(Map.get(udfd, k))), do: label
                  if missing == [], do: nil, else: "these limits are empty: #{Enum.join(missing, ", ")}"
              end

            cond do
              first_load and get_in(wi, ["docs", "files"]) in [nil, []] -> refuse.("The loan documents ZIP is required on the first load of a deal (on a refresh it is optional)")
              stage not in ["Pool Intake", "Pool Review"] -> refuse.("This deal is in stage #{inspect(stage)}. The tape can be loaded in Pool Intake, or corrected in Pool Review.")
              not approved.(policy_task) -> refuse.("The deal terms task is missing, not approved, or was approved by the person who prepared it.")
              not is_nil(terms_problem) -> refuse.("The deal terms are not usable: #{terms_problem}. Correct them in the terms task and have the credit head approve again.")
              others == :too_many -> refuse.("This originator has too many applications to check for double sales. Ask an administrator.")
              others == :error -> refuse.("Could not list the originator's other deals. Try again.")
              true ->
                case take_lock.(deal, ctx.run_id) do
                  {:error, reason} ->
                    refuse.(reason)

                  {:ok, locked} ->
                    limit = fn k -> to_string(Map.get(udfd, k) || "") end
                    {:ok,
                     %{
                       "ok" => true,
                       "deal_id" => to_string(locked.id),
                       "deal_code" => deal_code,
                       "branch" => orig,
                       "stage" => stage,
                       "first_load" => first_load,
                       "other_deals" => others,
                       "cut_off_date" => limit.("cut_off_date"),
                       "assigned_share_pct" => limit.("assigned_share_pct"),
                       "limits" => %{
                         "lim_min_mob_months" => limit.("lim_min_mob_months"),
                         "lim_max_overdue_rs" => limit.("lim_max_overdue_rs"),
                         "lim_max_dpd_history" => limit.("lim_max_dpd_history"),
                         "lim_max_bounces_12m" => limit.("lim_max_bounces_12m"),
                         "lim_min_mhp_months" => limit.("lim_min_mhp_months"),
                         "lim_max_tenure_months" => limit.("lim_max_tenure_months"),
                         "lim_max_ltv_pct" => limit.("lim_max_ltv_pct")
                       },
                       "render_component" => list.("Deal check", [["Deal", deal_code], ["Stage", stage]])
                     }}
                end
            end
          else
            {:deal, {:error, reason}} -> refuse.(reason)
            {:deal, :none} ->
              ids =
                case Dash.Applications.list_applications(%{filters: [%{field: :status, op: :==, value: "Active"}], page_size: 100}) do
                  {:ok, {apps, _meta}} ->
                    apps
                    |> Enum.filter(fn a -> to_string(a.product_id) == deal_product_id and a.archived == false end)
                    |> Enum.map(fn a -> a.lender_unique_id end)
                    |> Enum.take(20)
                    |> Enum.join(", ")
                  _ -> ""
                end
              refuse.("Deal #{inspect(deal_code)} was not found. Active deals: #{if ids == "", do: "none found", else: ids}")
          end
        end
      ]

      inspect_step = [
        "inspect_csv",
        "Inspect Pool Tape",
        [["load_deal"], fn _wi, sr, _ctx -> get_in(sr, ["load_deal", "ok"]) == true end],
        fn wi, step_results, _message, ctx ->
          unquote(mf1_helpers_ast)
          deal = Map.get(step_results, "load_deal", %{})
          deal = Map.put(deal, "cut_off_date", get_in(step_results, ["inspect_csv", "effective_cut_off"]) || Map.get(deal, "cut_off_date"))
          deal_id = Map.get(deal, "deal_id")
          fail = fn reason ->
            release_lock.(deal_id)
            {:failed, %{"ok" => false, "reason" => reason, "render_component" => list.("Pool Tape Inspection", [["Refused", reason]])}}
          end

          inspected =
            try do
              Dash.MetaFlows.Extensions.CSVExtractor.inspect_csv(wi, csv_config, %{run_id: ctx.run_id})
            rescue
              error -> {:crashed, Exception.message(error)}
            end

          case inspected do
            {:crashed, message} ->
              fail.("The tape could not be read: #{message}")

            {:ok, result} ->
              entries = Map.get(result, "rows", [])
              ids = Enum.map(entries, fn e -> col.(e, "loan_id") end)
              folders = entries |> Enum.map(fn e -> col.(e, "case_folder") end) |> Enum.reject(&(&1 == ""))
              declared_rows = num.(get_in(wi, ["deal", "declared_rows"]))
              declared_pos = num.(get_in(wi, ["deal", "declared_pos"]))
              pos_sum = entries |> Enum.map(fn e -> num.(col.(e, "pos_at_cutoff")) || 0.0 end) |> Enum.reduce(0.0, &(&1 + &2))
              # The tape's own cut-off (column cutoff_date) sets this run's cut-off (9 Oct 2026): a first load must match the deal's
              # approved cut-off; a refresh must be later than the deal's current cut-off. The approved limits never change here.
              tape_cuts = entries |> Enum.map(fn e -> parse_date.(col.(e, "cutoff_date")) end) |> Enum.uniq()
              deal_cut = parse_date.(Map.get(deal, "cut_off_date"))
              tape_cut = case tape_cuts do [%Date{} = d] -> d; _ -> nil end

              cond do
                entries == [] -> fail.("The tape has no rows")
                is_nil(tape_cut) -> fail.("Every row of the tape must carry the same valid cutoff_date (found: #{tape_cuts |> Enum.map(&inspect/1) |> Enum.join(", ")})")
                Map.get(deal, "first_load") == true and Date.compare(tape_cut, deal_cut) != :eq ->
                  fail.("The tape's cut-off #{Date.to_iso8601(tape_cut)} differs from the deal's approved cut-off #{Date.to_iso8601(deal_cut)}")
                Map.get(deal, "first_load") != true and Date.compare(tape_cut, deal_cut) == :lt ->
                  fail.("The refreshed tape's cut-off #{Date.to_iso8601(tape_cut)} is earlier than the deal's current cut-off #{Date.to_iso8601(deal_cut)}")
                Date.compare(tape_cut, Date.utc_today()) == :gt -> fail.("The tape's cut-off #{Date.to_iso8601(tape_cut)} is in the future")
                Enum.any?(ids, &(&1 == "")) -> fail.("I1: a row has no loan_id")
                length(ids) != length(Enum.uniq(ids)) -> fail.("I1: loan_id is not unique in the file")
                (folders -- Enum.uniq(folders)) != [] -> fail.("Two rows share the same case_folder; each loan needs its own document folder")
                Enum.any?(entries, fn e -> cf = col.(e, "case_folder"); cf != "" and cf != col.(e, "loan_id") and cf in ids end) -> fail.("A case_folder is the same as another loan's loan_id; document folders would be mixed up")
                # Dash requires every form field, so the declared totals were removed (9 Oct 2026); MF1 takes the totals from the tape.
                # These checks stay for API callers that still send declared_rows / declared_pos.
                not is_nil(declared_rows) and length(entries) != round(declared_rows) -> fail.("The tape has #{length(entries)} loans but #{round(declared_rows)} were declared")
                not is_nil(declared_pos) and abs(pos_sum - declared_pos) > 1.0 -> fail.("The tape totals Rs #{Float.round(pos_sum, 2)} of principal outstanding but Rs #{declared_pos} was declared")
                true -> {:ok, Map.merge(result, %{"ok" => true, "effective_cut_off" => Date.to_iso8601(tape_cut), "render_component" => csv_inspect_render.(result)})}
              end

            {:error, reason} ->
              release_lock.(deal_id)
              result = normalize_result.(reason)
              {:failed, with_render.(Map.put(result, "ok", false), csv_inspect_render.(result))}
          end
        end
      ]

      row_steps =
        rows
        |> Enum.with_index(1)
        |> Enum.map(fn {row_entry, index} ->
          [
            "create_case_#{index}",
            "Create Pool Loan #{index}",
            [["inspect_csv"], fn _wi, sr, _ctx -> get_in(sr, ["inspect_csv", "ok"]) == true end],
            fn wi, step_results, _message, ctx ->
              unquote(mf1_helpers_ast)
              # A crash or a hang inside a row step used to stall the whole run with no trace; report it as a failed row instead.
              try do
              :logger.warning("DA MF1 row #{index}: start")
              deal = Map.get(step_results, "load_deal", %{})
              deal = Map.put(deal, "cut_off_date", get_in(step_results, ["inspect_csv", "effective_cut_off"]) || Map.get(deal, "cut_off_date"))
              limits = Map.get(deal, "limits", %{})
              deal_code = Map.get(deal, "deal_code")
              loan_id = col.(row_entry, "loan_id")
              key = "#{deal_code}-#{loan_id}"
              cut = parse_date.(Map.get(deal, "cut_off_date"))
              share = Map.get(deal, "assigned_share_pct")
              fail_row = fn reason -> {:error, with_render.(%{"status" => "failed", "error" => reason, "loan_id" => loan_id, "loan_key" => key}, case_row_render.(%{"status" => "failed", "error" => reason, "loan_id" => loan_id})) } end
              # Keep the deal's run lock fresh on long runs (1,000-loan books outlive a fixed lock).
              if rem(index, 25) == 0 and Map.get(deal, "deal_id") do
                try do merge_udfd.(Dash.Applications.get_application!(Map.get(deal, "deal_id")), %{"mf_run_lock" => "#{ctx.run_id}|#{DateTime.to_iso8601(DateTime.utc_now())}"}, %{}) rescue _ -> :ok end
              end

              # I2: not Shortlisted, Selected or Assigned in any other deal of this originator.
              other_issue =
                Enum.find_value(Map.get(deal, "other_deals", []), fn other ->
                  case lookup.("#{other}-#{loan_id}", pool_product_id) do
                    {:ok, loan} ->
                      st = Map.get(loan, :status) || Map.get(loan, "status")
                      if st in ["Shortlisted", "Selected", "Assigned"], do: "I2: already #{st} in deal #{other}", else: nil
                    {:error, reason} -> "I2: lookup error (#{reason})"
                    :none -> nil
                  end
                end)

              existing = lookup.(key, pool_product_id)

              # A loan already in this deal is refreshed in place (same record, documents and DD task); others are created.
              refresh? = match?({:ok, _}, existing)

              cond do
                other_issue != nil -> fail_row.(other_issue)
                match?({:error, _}, existing) -> fail_row.(elem(existing, 1))
                true ->
                  # ---- Integrity I3-I8 and the rule set from DA_Demo_Sample_Cases_20/00_POOL_FILES/Case_Index.xlsx, tab 'Rule set':
                  # L1 L2 L3 L3A L4 L6 L7 L8 L9 L11 L13 S1 S2 BN, each HARD or SOFT. Strict dates; nothing here raises. ----
                  sanctioned = num.(col.(row_entry, "sanctioned_amount"))
                  pos = num.(col.(row_entry, "pos_at_cutoff"))
                  disb = parse_date.(col.(row_entry, "disbursal_date"))
                  tenure_text = int_text.(col.(row_entry, "tenure_months"))
                  tenure = if tenure_text == "", do: nil, else: String.to_integer(tenure_text) * 1.0
                  overdue = num.(col.(row_entry, "overdue_at_cutoff"))
                  current_dpd = num.(col.(row_entry, "current_dpd"))
                  max_dpd = num.(col.(row_entry, "max_dpd_since_inception"))
                  bounces = num.(col.(row_entry, "bounces_last_12m"))
                  ltv_sanction = num.(col.(row_entry, "ltv_at_sanction_pct"))
                  tape_cut = parse_date.(col.(row_entry, "cutoff_date"))
                  cersai_raw = col.(row_entry, "cersai_registration_date")
                  cersai = parse_date.(cersai_raw)
                  yn = fn name ->
                    case String.upcase(col.(row_entry, name)) do
                      v when v in ["Y", "YES"] -> "Y"
                      v when v in ["N", "NO"] -> "N"
                      _ -> ""
                    end
                  end
                  restructured = yn.("restructured")
                  fully_disbursed = yn.("fully_disbursed")
                  asset_class = String.downcase(col.(row_entry, "asset_classification"))
                  kyc = String.downcase(col.(row_entry, "kyc_status"))
                  modes = %{"nach" => "NACH", "cheque" => "Cheque", "cash" => "Cash"}
                  freqs = %{"monthly" => "Monthly", "quarterly" => "Quarterly", "bullet" => "Bullet"}
                  mode = Map.get(modes, String.downcase(col.(row_entry, "collection_mode")), "")
                  frequency = Map.get(freqs, String.downcase(col.(row_entry, "repayment_frequency")), "")
                  secured_raw = col.(row_entry, "secured") |> String.downcase()
                  secured = cond do
                    secured_raw in ["true", "y", "yes", "1"] -> true
                    secured_raw in ["false", "n", "no", "0"] -> false
                    true -> nil
                  end
                  loan_type = Map.get(loan_types, col.(row_entry, "loan_type") |> String.downcase())
                  bureau = Map.get(bureaus, col.(row_entry, "bureau_name") |> String.downcase())
                  state_ok = String.downcase(col.(row_entry, "state")) in states
                  date_fields = ["first_repayment_date", "cersai_registration_date", "next_due_date"]
                  bad_dates = Enum.filter(date_fields, fn f -> col.(row_entry, f) != "" and is_nil(parse_date.(col.(row_entry, f))) end)
                  lim = fn k -> num.(Map.get(limits, k)) end
                  months_between = fn d1, d2 -> (d2.year - d1.year) * 12 + (d2.month - d1.month) - if(d2.day < d1.day, do: 1, else: 0) end
                  show = fn
                    nil -> "-"
                    n -> if n == Float.round(n * 1.0, 0), do: Integer.to_string(round(n)), else: to_string(n)
                  end

                  mob = if is_nil(disb) or is_nil(cut), do: nil, else: months_between.(disb, cut)
                  mhp = if is_nil(cersai) or is_nil(cut), do: nil, else: months_between.(cersai, cut)

                  integrity =
                    [
                      {is_nil(pos) or is_nil(sanctioned) or pos > sanctioned, "I3: POS must parse and be <= sanctioned amount"},
                      {is_nil(disb) or is_nil(cut) or Date.compare(disb, cut) == :gt, "I4: disbursal date must parse and be <= cut-off date"},
                      {is_nil(tenure) or is_nil(mob) or tenure <= mob, "I5: tenure must exceed months on book"},
                      {not state_ok, "I6: state is not in the Indian states/UT list"},
                      {bad_dates != [] or is_nil(loan_type) or is_nil(bureau) or mode == "" or frequency == "" or is_nil(secured), "I7: a date does not parse, or loan_type, bureau_name, collection_mode, repayment_frequency or secured has a value that is not allowed"},
                      {is_nil(tape_cut) or is_nil(cut) or Date.compare(tape_cut, cut) != :eq, "I8: tape cutoff_date differs from the deal cut-off date"}
                    ]
                    |> Enum.filter(fn {bad, _} -> bad end)
                    |> Enum.map(fn {_, msg} -> msg end)

                  # {code, severity, input_missing?, failed?, text}
                  rules = [
                    {"L1", "HARD", is_nil(overdue) or is_nil(lim.("lim_max_overdue_rs")), overdue != nil and lim.("lim_max_overdue_rs") != nil and overdue > lim.("lim_max_overdue_rs"), "Not overdue at cut-off: overdue Rs #{show.(overdue)}, DPD #{show.(current_dpd)}"},
                    {"L2", "SOFT", is_nil(max_dpd) or is_nil(lim.("lim_max_dpd_history")), max_dpd != nil and lim.("lim_max_dpd_history") != nil and max_dpd > lim.("lim_max_dpd_history"), "Max DPD since inception <= #{show.(lim.("lim_max_dpd_history"))}: max DPD #{show.(max_dpd)}"},
                    {"L3", "HARD", is_nil(tenure) or is_nil(secured) or is_nil(lim.("lim_min_mhp_months")) or (tenure > 24 and secured == true and is_nil(mhp)), tenure != nil and tenure > 24 and secured == true and mhp != nil and lim.("lim_min_mhp_months") != nil and mhp < lim.("lim_min_mhp_months"), "MHP: >= #{show.(lim.("lim_min_mhp_months"))} months from CERSAI registration (tenure > 24 m): #{show.(mhp)} months"},
                    {"L3A", "SOFT", is_nil(mob) or is_nil(lim.("lim_min_mob_months")), mob != nil and lim.("lim_min_mob_months") != nil and mob < lim.("lim_min_mob_months"), "Seasoning: >= #{show.(lim.("lim_min_mob_months"))} months on book: MOB #{show.(mob)}"},
                    {"L4", "SOFT", is_nil(tenure) or is_nil(lim.("lim_max_tenure_months")), tenure != nil and lim.("lim_max_tenure_months") != nil and tenure > lim.("lim_max_tenure_months"), "Original tenure <= #{show.(lim.("lim_max_tenure_months"))} months: #{show.(tenure)}"},
                    {"L6", "SOFT", frequency == "", frequency != "" and frequency != "Monthly", "Monthly repayment: #{frequency}"},
                    {"L7", "HARD", restructured == "", restructured == "Y", "Not restructured: #{restructured}"},
                    {"L8", "HARD", asset_class == "", asset_class != "" and asset_class != "standard", "Standard asset: #{col.(row_entry, "asset_classification")}"},
                    {"L9", "HARD", kyc == "", kyc != "" and kyc != "verified", "KYC verified: #{col.(row_entry, "kyc_status")}"},
                    {"L11", "SOFT", fully_disbursed == "", fully_disbursed == "N", "Fully disbursed: #{fully_disbursed}"},
                    {"L13", "HARD", is_nil(pos), pos != nil and round(pos * 100) <= 0, "Live loan (POS > 0): POS #{show.(pos)}"},
                    {"S1", "HARD", is_nil(secured) or (secured == true and cersai_raw != "" and is_nil(cersai)), secured == true and cersai_raw == "", "Security interest registered on CERSAI: #{if cersai_raw == "", do: "not registered", else: cersai_raw}"},
                    {"S2", "SOFT", is_nil(secured) or (secured == true and (is_nil(ltv_sanction) or is_nil(lim.("lim_max_ltv_pct")))), secured == true and ltv_sanction != nil and lim.("lim_max_ltv_pct") != nil and ltv_sanction > lim.("lim_max_ltv_pct"), "LTV at sanction <= #{show.(lim.("lim_max_ltv_pct"))}%: #{show.(ltv_sanction)}%"},
                    {"BN", "SOFT", is_nil(bounces) or is_nil(lim.("lim_max_bounces_12m")), bounces != nil and lim.("lim_max_bounces_12m") != nil and bounces > lim.("lim_max_bounces_12m"), "Bounces in last 12 months <= #{show.(lim.("lim_max_bounces_12m"))}: #{show.(bounces)}"}
                  ]
                  failed = Enum.filter(rules, fn {_, _, _, f, _} -> f end)
                  missing = Enum.filter(rules, fn {_, _, m, f, _} -> m and not f end)
                  screening_result =
                    cond do
                      Enum.any?(failed, fn {_, sev, _, _, _} -> sev == "HARD" end) -> "REJECTED_HARD"
                      failed != [] -> "REJECTED_SOFT"
                      integrity != [] or missing != [] -> "DATA_MISSING"
                      true -> "ELIGIBLE"
                    end
                  status =
                    case screening_result do
                      "ELIGIBLE" -> "Eligible"
                      "DATA_MISSING" -> "Data missing"
                      _ -> "Not eligible"
                    end

                  raw = %{
                    "lender_unique_id" => key, "orig_loan_id" => loan_id, "deal_code" => deal_code, "cut_off_date" => Map.get(deal, "cut_off_date"),
                    "assigned_share_pct" => share, "mob_months" => if(is_nil(mob), do: "", else: mob),
                    "screening_result" => screening_result,
                    "created_ts" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
                    # Prefilled due-diligence outcome; the reviewer confirms or changes it in the DD task.
                    "dd_suggested" => (if screening_result == "ELIGIBLE", do: "Pass", else: "Fail"),
                    "pos_paise" => if(is_nil(pos), do: "", else: round(pos * 100)),
                    "integrity_issues" => Enum.join(integrity, "; "),
                    "failed_rules" => failed |> Enum.map(fn {r, _, _, _, _} -> r end) |> Enum.join("; "),
                    "fail_reasons" =>
                      ((failed |> Enum.map(fn {r, sev, _, _, why} -> "#{r} (#{sev}) #{why}" end)) ++
                         (missing |> Enum.map(fn {r, _, _, _, _} -> "#{r}: data missing" end)) ++
                         (if secured == false, do: ["S1/S2: N/A: unsecured"], else: []))
                      |> Enum.join("; "),
                    "status" => status,
                    "added_at_refresh" => if(Map.get(deal, "first_load") == true, do: "", else: "Yes"),
                    "secured_bool" => (cond do
                      secured == true -> "true"
                      secured == false -> "false"
                      true -> ""
                    end),
                    "collection_mode" => mode,
                    "repayment_frequency" => frequency,
                    "loan_type_mapped" => loan_type || "",
                    "credit_bureau" => bureau || "",
                    "disbursal_date" => if(is_nil(disb), do: "", else: Date.to_iso8601(disb)),
                    "branch_name" => Map.get(deal, "branch")
                  }
                  raw = Enum.reduce(limits, raw, fn {k, v}, acc -> Map.put(acc, k, v) end)
                  tape_headers = csv_config.required_columns -- ["disbursal_date"]
                  numeric_headers = ["sanctioned_amount", "roi_pct", "emi", "pos_at_cutoff", "collateral_value", "overdue_at_cutoff", "max_dpd_since_inception", "bounces_last_12m", "current_dpd", "ltv_at_sanction_pct"]
                  integer_headers = ["tenure_months", "pincode", "bureau_score"]
                  raw =
                    Enum.reduce(tape_headers, raw, fn h, acc ->
                      value = col.(row_entry, h)
                      value =
                        cond do
                          h in date_fields -> (case parse_date.(value) do nil -> ""; d -> Date.to_iso8601(d) end)
                          h in integer_headers -> int_text.(value)
                          h in numeric_headers and value != "" and is_nil(num.(value)) -> ""
                          true -> value
                        end
                      Map.put_new(acc, h, value)
                    end)
                  computed = Map.new(raw, fn {k, v} -> {k, jenc.(v)} end)

                  if refresh? do
                    # ---- Refresh in place: keep the previous figures, label the movement, re-run the Insights. ----
                    loan = elem(existing, 1)
                    old = udfd_of.(loan)
                    old_status = to_string(Map.get(loan, :status) || "")
                    # A shortlisted loan that is still eligible keeps its shortlist; a loan already in the final pool cannot be refreshed.
                    status = if old_status == "Shortlisted" and status == "Eligible", do: "Shortlisted", else: status
                    prev_result = to_string(Map.get(old, "screening_result") || "")
                    movement =
                      cond do
                        not is_nil(pos) and round(pos * 100) <= 0 -> "Closed or prepaid"
                        prev_result == "ELIGIBLE" and screening_result == "ELIGIBLE" -> "Still eligible"
                        prev_result == "ELIGIBLE" -> "Newly rejected"
                        screening_result == "ELIGIBLE" -> "Now eligible"
                        true -> "Still rejected"
                      end
                    dd_task = Dash.Repo.get_by(Dash.Applications.Task, application_id: loan.id, stage_name: "Loan Review", stub: "dd_checklist")
                    dd_done = not is_nil(dd_task) and to_string(Map.get(dd_task, :maker_status)) == "done"
                    renames = %{"secured_bool" => "secured", "loan_type_mapped" => "loan_type", "credit_bureau" => "bureau_name"}
                    drop = ["lender_unique_id", "created_ts", "status", "branch_name", "added_at_refresh"]
                    changes =
                      raw
                      |> Enum.reject(fn {k, _} -> k in drop end)
                      |> Enum.map(fn {k, v} -> {Map.get(renames, k, k), v} end)
                      |> Map.new()
                    changes = if dd_done, do: changes, else: Map.put(changes, "dd_outcome", Map.get(raw, "dd_suggested"))
                    changes =
                      Map.merge(changes, %{
                        "prev_screening_result" => prev_result, "prev_pos_paise" => Map.get(old, "pos_paise"), "prev_current_dpd" => Map.get(old, "current_dpd"),
                        "prev_overdue_at_cutoff" => Map.get(old, "overdue_at_cutoff"), "prev_max_dpd_since_inception" => Map.get(old, "max_dpd_since_inception"),
                        "prev_bounces_last_12m" => Map.get(old, "bounces_last_12m"), "prev_cut_off_date" => Map.get(old, "cut_off_date"),
                        "refresh_movement" => movement, "refreshed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
                      })
                    # The figures at the first upload, set once and never overwritten: the deal's change review compares against them.
                    changes =
                      Enum.reduce(["screening_result", "pos_paise", "current_dpd", "overdue_at_cutoff", "max_dpd_since_inception", "bounces_last_12m", "cut_off_date", "failed_rules"], changes, fn k, acc ->
                        case Map.get(old, "first_" <> k) do
                          v when v not in [nil, ""] -> Map.put(acc, "first_" <> k, v)
                          _ -> Map.put(acc, "first_" <> k, Map.get(old, k))
                        end
                      end)
                    if old_status in ["Selected", "Assigned"] do
                      fail_row.("This loan is already in the final pool (#{old_status}); a refresh cannot change it")
                    else
                    case merge_udfd.(Dash.Applications.get_application!(loan.id), changes, %{status: status}) do
                      {:ok, _} ->
                        try do Dash.Automation.Runner.run(loan.id, "Loan Review") rescue _ -> :ok end
                        r = %{"status" => "success", "application_id" => to_string(loan.id), "loan_id" => loan_id, "loan_key" => key, "loan_status" => status, "movement" => movement}
                        {:ok, with_render.(r, case_row_render.(Map.put(r, "status", "refreshed: " <> movement)))}
                      other ->
                        fail_row.("The loan could not be refreshed: #{inspect(other) |> String.slice(0, 160)}")
                    end
                    end
                  else
                  :logger.warning("DA MF1 row #{index}: create_case start")
                  created = Dash.MetaFlows.Extensions.CSVExtractor.create_case(row_entry, Map.put(wi, "computed", computed), csv_config)
                  :logger.warning("DA MF1 row #{index}: create_case returned #{elem(created, 0)}")
                  case created do
                    {:ok, result} ->
                      # Run the Loan Review checks now, so the loan opens with its Insights; the summary step runs them again after the documents are attached.
                      case Map.get(normalize_result.(result), "application_id") do
                        new_id when is_binary(new_id) -> try do Dash.Automation.Runner.run(new_id, "Loan Review") rescue _ -> :ok end
                        _ -> :ok
                      end
                      result = Map.merge(normalize_result.(result), %{"loan_id" => loan_id, "loan_key" => key, "loan_status" => status, "movement" => (if Map.get(deal, "first_load") == true, do: "", else: "Added at refresh")})
                      {:ok, with_render.(result, case_row_render.(result))}

                    {:error, result} ->
                      # The raw reason can echo the record (including the borrower's name), so the run page shows a generic line; the detail stays in the run data.
                      result = Map.merge(normalize_result.(result), %{"loan_id" => loan_id, "loan_key" => key, "error_detail" => inspect(result)})
                      shown = Map.merge(result, %{"status" => "failed", "error" => "Dash did not accept this loan record. Open the run details for the reason."})
                      {:error, with_render.(shown, case_row_render.(shown))}
                  end
                  end
              end
              rescue
                e ->
                  r = %{"status" => "failed", "loan_id" => col.(row_entry, "loan_id"), "error" => "Row step crashed: " <> Exception.message(e)}
                  {:error, with_render.(r, case_row_render.(r))}
              catch
                kind, reason ->
                  r = %{"status" => "failed", "loan_id" => col.(row_entry, "loan_id"), "error" => "Row step #{kind}: #{inspect(reason)}"}
                  {:error, with_render.(r, case_row_render.(r))}
              end
            end
          ]
        end)

      row_step_ids = Enum.map(row_steps, fn [step_id | _rest] -> step_id end)
      summary_dependencies = if row_step_ids == [], do: ["inspect_csv"], else: row_step_ids

      attach_step = [
        "attach_docs",
        "Attach Loan Documents",
        [summary_dependencies, fn _wi, sr, _ctx -> get_in(sr, ["inspect_csv", "ok"]) == true end],
        fn wi, step_results, _message, ctx ->
          unquote(mf1_helpers_ast)
          deal = Map.get(step_results, "load_deal", %{})
          deal = Map.put(deal, "cut_off_date", get_in(step_results, ["inspect_csv", "effective_cut_off"]) || Map.get(deal, "cut_off_date"))
          deal_code = Map.get(deal, "deal_code")
          entries = step_results |> Map.get("inspect_csv", %{}) |> Map.get("rows", [])
          issue = fn text -> {:ok, %{"ok" => true, "docs_issues" => 1, "docs_issue_text" => text, "render_component" => list.("Documents", [["Issue", text]])}} end

          if get_in(wi, ["docs", "files"]) in [nil, []] do
            {:ok, %{"ok" => true, "docs_issues" => 0, "docs_matched" => 0, "docs_files_attached" => 0, "render_component" => list.("Documents", [["Documents", "none supplied (correction run)"]])}}
          else
            try do
              case Dash.MetaFlows.Extensions.ZipPackage.inspect(wi, run_id: ctx.run_id, zip_path: ["docs", "files"], extract_dir: "da-pool-pack") do
                {:ok, %{"files" => files} = package} ->
                  by_name =
                    for e <- entries, name <- [col.(e, "case_folder"), col.(e, "loan_id")], name != "", into: %{} do
                      {name, "#{deal_code}-#{col.(e, "loan_id")}"}
                    end

                  visible =
                    Enum.reject(files, fn f ->
                      "__MACOSX" in Path.split(f["filename"]) or String.starts_with?(Path.basename(f["filename"]), ".")
                    end)

                  depth =
                    Enum.find([0, 1], 0, fn d ->
                      Enum.any?(visible, fn f ->
                        parts = Path.split(f["filename"])
                        length(parts) > d + 1 and Map.has_key?(by_name, Enum.at(parts, d))
                      end)
                    end)

                  placed =
                    Enum.flat_map(visible, fn f ->
                      parts = Path.split(f["filename"])
                      if length(parts) > depth + 1 do
                        rest = Enum.drop(parts, depth + 1)
                        [{Enum.at(parts, depth), (if length(rest) > 1, do: hd(rest), else: "CASE"), f}]
                      else
                        []
                      end
                    end)

                  by_folder =
                    placed
                    |> Enum.reject(fn {folder, category, _} -> String.starts_with?(folder, "00_") or category == "CASE" end)
                    |> Enum.group_by(fn {folder, _, _} -> folder end)

                  outcomes =
                    Enum.map(by_folder, fn {folder, items} ->
                      key = Map.get(by_name, folder)
                      target = if key, do: lookup.(key, pool_product_id), else: :none

                      case target do
                        {:ok, loan} ->
                          if Map.get(udfd_of.(loan), "deal_code") != deal_code do
                            %{"folder" => folder, "matched" => false, "detail" => "loan belongs to another deal", "attached" => 0, "skipped" => 0, "errors" => []}
                          else
                            loan = Dash.Applications.get_application!(loan.id)
                            raw_existing = Map.get(loan, :attachments)
                            existing = if is_map(raw_existing), do: raw_existing, else: %{}

                            {new_files, skipped, errors} =
                              Enum.reduce(items, {%{}, 0, []}, fn {_folder, category, file}, {acc, skipped, errs} ->
                                base = Path.basename(file["filename"])
                                rest = Enum.drop(Path.split(file["filename"]), depth + 1)
                                middle = if length(rest) > 2, do: Enum.at(rest, 1) <> "__", else: ""
                                name = "#{category}__#{middle}#{base}"
                                size = case File.stat(file["path"]) do {:ok, %{size: sz}} -> to_string(sz); _ -> nil end
                                same = fn {_k, desc} ->
                                  is_map(desc) and Map.get(desc, "client_name") == name and not is_nil(size) and to_string(Map.get(desc, "client_size")) == size
                                end

                                if Enum.any?(existing, same) or Enum.any?(acc, same) do
                                  {acc, skipped + 1, errs}
                                else
                                  case Dash.MetaFlows.MaterializedFileUploader.upload(%{"path" => file["path"], "name" => name}) do
                                    {:ok, a} -> {Map.put(acc, a["s3_path"], a), skipped, errs}
                                    _ -> {acc, skipped, errs ++ ["a #{category} file could not be stored"]}
                                  end
                                end
                              end)

                            merge_errors =
                              cond do
                                not is_nil(raw_existing) and not is_map(raw_existing) -> ["attachments field is not a map"]
                                map_size(new_files) == 0 -> []
                                Enum.any?(new_files, fn {k, d} -> Map.has_key?(existing, k) and Map.get(existing, k) != d end) -> ["attachment key conflict"]
                                true ->
                                  case Dash.Repo.update(Ecto.Changeset.change(loan, %{attachments: Map.merge(existing, new_files)})) do
                                    {:ok, _} -> []
                                    _ -> ["the documents could not be saved on the loan"]
                                  end
                              end

                            %{"folder" => folder, "matched" => true, "detail" => "", "attached" => map_size(new_files), "skipped" => skipped, "errors" => errors ++ merge_errors}
                          end

                        _ ->
                          %{"folder" => folder, "matched" => false, "detail" => (if key, do: "no loan was created for it", else: "it is not in the tape (case_folder or loan_id)"), "attached" => 0, "skipped" => 0, "errors" => []}
                      end
                    end)

                  matched = Enum.filter(outcomes, & &1["matched"])
                  unmatched = Enum.reject(outcomes, & &1["matched"])
                  file_errors = Enum.flat_map(matched, fn o -> Enum.map(o["errors"], &(o["folder"] <> ": " <> &1)) end)
                  # On a refresh the ZIP carries only new documents (query answers, added loans): a loan without a folder is a problem
                  # only if it still has no documents at all.
                  has_docs = fn e ->
                    case lookup.("#{deal_code}-#{col.(e, "loan_id")}", pool_product_id) do
                      {:ok, loan} -> map_size(Map.get(loan, :attachments) || %{}) > 0
                      _ -> false
                    end
                  end
                  no_docs =
                    for e <- entries, not Enum.any?([col.(e, "case_folder"), col.(e, "loan_id")], &Map.has_key?(by_folder, &1)),
                        Map.get(deal, "first_load") == true or not has_docs.(e), do: col.(e, "loan_id")
                  problems =
                    Enum.map(unmatched, &(&1["folder"] <> ": " <> &1["detail"])) ++ file_errors ++
                      (if no_docs == [], do: [], else: ["no documents for loans: " <> Enum.join(no_docs, ", ")])
                  cleanup_zip.(package)

                  {:ok,
                   %{
                     "ok" => true,
                     "docs_matched" => length(matched),
                     "docs_files_attached" => matched |> Enum.map(& &1["attached"]) |> Enum.sum(),
                     "docs_files_skipped" => matched |> Enum.map(& &1["skipped"]) |> Enum.sum(),
                     "docs_issues" => length(problems),
                     "docs_issue_text" => Enum.join(problems, " | "),
                     "render_component" =>
                       list.("Documents", [
                         ["Folders matched", length(matched)],
                         ["Files attached", matched |> Enum.map(& &1["attached"]) |> Enum.sum()],
                         ["Files skipped (already present)", matched |> Enum.map(& &1["skipped"]) |> Enum.sum()],
                         ["Issues", if(problems == [], do: "none", else: Enum.join(problems, " | "))]
                       ])
                   }}

                {:error, reason} ->
                  issue.("The documents ZIP could not be read")
              end
            rescue
              _ -> issue.("The document step stopped unexpectedly")
            after
              cleanup_zip.(%{"workspace" => Path.join([System.tmp_dir!(), "dash_zip_package", to_string(ctx.run_id)])})
            end
          end
        end
      ]

      summary_step = [
        "summarize_pool_tape",
        "Summarize Pool Tape",
        [["attach_docs"]],
        fn wi, step_results, _message, _ctx ->
          unquote(mf1_helpers_ast)
          deal = Map.get(step_results, "load_deal", %{})
          deal = Map.put(deal, "cut_off_date", get_in(step_results, ["inspect_csv", "effective_cut_off"]) || Map.get(deal, "cut_off_date"))
          inspected = Map.get(step_results, "inspect_csv", %{})
          results =
            step_results
            |> Enum.filter(fn {step_id, _} -> String.starts_with?(step_id, "create_case_") end)
            |> Enum.map(fn {_, result} -> result end)
          summary = Dash.MetaFlows.Extensions.CSVExtractor.summarize_cases(inspected, results)
          docs = Map.get(step_results, "attach_docs", %{})
          docs_issues = Map.get(docs, "docs_issues", 1)
          summary =
            Map.merge(summary, %{
              "docs_matched" => Map.get(docs, "docs_matched", 0),
              "docs_files_attached" => Map.get(docs, "docs_files_attached", 0),
              "docs_issue_text" => Map.get(docs, "docs_issue_text") || (if docs_issues > 0, do: "the document step did not complete", else: nil)
            })

          # Move the loans this run created into Loan Review (after their documents are attached, so the Insights see them).
          move_errors =
            for r <- results, id = Map.get(r, "application_id"), is_binary(id), Map.get(r, "status") == "success",
                (case advance_loan.(id) do :ok -> false; _ -> true end),
                do: Map.get(r, "loan_id") || id
          summary = Map.merge(summary, %{"loans_moved_to_loan_review" => Enum.count(results, &(Map.get(&1, "status") == "success")) - length(move_errors),
            "loans_not_moved" => Enum.join(move_errors, ", ")})

          deal_rec = if Map.get(deal, "deal_id"), do: Dash.Applications.get_application!(Map.get(deal, "deal_id")), else: nil

          if deal_rec != nil do
            udfd = udfd_of.(deal_rec)
            # loan_keys: every row of the file whose non-archived loan now exists with this deal_code (plan s7.4 Summary).
            present =
              inspected
              |> Map.get("rows", [])
              |> Enum.map(fn e -> "#{Map.get(deal, "deal_code")}-#{col.(e, "loan_id")}" end)
              |> Enum.filter(fn k ->
                case lookup.(k, pool_product_id) do
                  {:ok, loan} -> Map.get(udfd_of.(loan), "deal_code") == Map.get(deal, "deal_code")
                  _ -> false
                end
              end)
            existing_keys = udfd |> Map.get("loan_keys") |> to_string() |> String.split("\n", trim: true) |> Enum.map(&String.trim/1)
            all_keys = Enum.uniq(existing_keys ++ present)
            # Refresh: a loan already in the deal but absent from the refreshed tape is marked, never silently kept.
            if Map.get(deal, "first_load") != true do
              for k <- existing_keys -- present, {:ok, loan} <- [lookup.(k, pool_product_id)] do
                reason = "RT (HARD) Not in the refreshed tape at cut-off #{Map.get(deal, "cut_off_date")}"
                lu = udfd_of.(loan)
                firsts = for k <- ["screening_result", "pos_paise", "failed_rules", "cut_off_date"], into: %{}, do: {"first_" <> k, (case Map.get(lu, "first_" <> k) do v when v not in [nil, ""] -> v; _ -> Map.get(lu, k) end)}
                merge_udfd.(loan, Map.merge(firsts, %{"refresh_movement" => "Not in refreshed tape", "prev_screening_result" => Map.get(lu, "screening_result"),
                  "screening_result" => "REJECTED_HARD", "failed_rules" => "RT", "fail_reasons" => reason,
                  "refreshed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}), %{status: "Not eligible"})
                try do Dash.Automation.Runner.run(loan.id, "Loan Review") rescue _ -> :ok end
              end
            end
            # Pool totals the Deal BRE reads (it cannot read the loans): counts and POS by screening result, loans with documents.
            # Funnel counts cover the loans of this run's tape (removed loans are reported in the change review).
            loan_rows =
              for k <- present, {:ok, loan} <- [lookup.(k, pool_product_id)] do
                u = udfd_of.(loan)
                att = Map.get(loan, :attachments)
                pos_paise = case num.(Map.get(u, "pos_paise")) do nil -> 0; n -> round(n) end
                {Map.get(u, "screening_result"), pos_paise, is_map(att) and map_size(att) > 0}
              end
            tape_rows =
              for k <- present, {:ok, loan} <- [lookup.(k, pool_product_id)] do
                {nil, (case num.(Map.get(udfd_of.(loan), "pos_paise")) do nil -> 0; n -> round(n) end), nil}
              end
            tally = fn result ->
              rows = Enum.filter(loan_rows, fn {r, _, _} -> r == result end)
              {length(rows), rows |> Enum.map(fn {_, p, _} -> p end) |> Enum.sum()}
            end
            {elig_n, elig_p} = tally.("ELIGIBLE")
            {soft_n, soft_p} = tally.("REJECTED_SOFT")
            {hard_n, hard_p} = tally.("REJECTED_HARD")
            {miss_n, miss_p} = tally.("DATA_MISSING")
            changes = %{
              "loan_keys" => Enum.join(all_keys, "\n"), "mf_run_lock" => "",
              # The run's cut-off (from the tape) becomes the deal's current cut-off; the previous one is kept.
              "cut_off_date" => Map.get(deal, "cut_off_date"), "prev_cut_off_date" => Map.get(udfd, "cut_off_date"),
              # Reconciliation is against this run's tape: loans of this tape that exist, and the tape's own totals (declared below).
              "pool_loaded_count" => length(tape_rows), "pool_loaded_pos_paise" => tape_rows |> Enum.map(fn {_, p, _} -> p end) |> Enum.sum(),
              "pool_eligible_count" => elig_n, "pool_eligible_pos_paise" => elig_p, "pool_soft_count" => soft_n, "pool_soft_pos_paise" => soft_p,
              "pool_hard_count" => hard_n, "pool_hard_pos_paise" => hard_p, "pool_missing_count" => miss_n, "pool_missing_pos_paise" => miss_p,
              "pool_docs_loans" => Enum.count(loan_rows, fn {result, _, has_docs} -> has_docs and result != "REJECTED_HARD" end)
            }
            # The latest tape's totals (the declared fields left the form on 9 Oct 2026); refreshed on every run.
            changes =
              Map.merge(changes, %{
                "pool_rows_declared" => num.(get_in(wi, ["deal", "declared_rows"])) || length(Map.get(inspected, "rows", [])),
                "pool_pos_declared_rs" => num.(get_in(wi, ["deal", "declared_pos"])) || (Map.get(inspected, "rows", []) |> Enum.map(fn e -> num.(col.(e, "pos_at_cutoff")) || 0 end) |> Enum.sum())
              })
            merge_udfd.(deal_rec, changes, %{})
            # A clean run (no failed rows, no document issues, every loan in Loan Review) moves the Deal from Pool Intake to Pool Review,
            # where the "Shortlist and final pool" task shows the pool screening preview. Same update as the loan move (user-approved
            # for loans and for this Deal move, 8 Oct 2026).
            clean_run = Map.get(summary, "failed", 0) == 0 and docs_issues == 0 and move_errors == []
            deal_stage = to_string(Dash.Applications.get_current_stage(Dash.Applications.get_application!(deal_rec.id)))
            deal_moved =
              if clean_run and deal_stage == "Pool Intake" do
                try do
                  Dash.NetworkUtils.update_version(
                    fn current_product ->
                      current = Dash.Applications.get_application!(deal_rec.id)
                      meta = %{"user" => "DA Tape and Documents Intake", "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second),
                        "application_status" => current.status,
                        "user_meta" => %{"name" => "DA Tape and Documents Intake", "email" => "", "id" => nil, "mobile" => "", "organisation" => "Mannjal"}}
                      stages_meta = Map.put((if is_map(current.stages_meta), do: current.stages_meta, else: %{}), "Pool Intake", meta)
                      Dash.Applications.change_application(current, %{"completed_stage" => "Pool Intake", "stages_meta" => stages_meta, "version" => current_product.version})
                      |> Ecto.Changeset.put_change(:completed_stage, "Pool Intake")
                      |> Ecto.Changeset.put_change(:stages_meta, stages_meta)
                      |> Dash.Applications.update_application()
                    end,
                    deal_product_id,
                    :application_only
                  )
                  to_string(Dash.Applications.get_current_stage(Dash.Applications.get_application!(deal_rec.id))) == "Pool Review"
                rescue
                  _ -> false
                end
              else
                false
              end
            # Refresh the Deal's Insights: Pool Intake always (it shows the intake result), plus the stage the Deal is in now.
            try do
              Dash.Automation.Runner.run(deal_rec.id, "Pool Intake")
              now_stage = to_string(Dash.Applications.get_current_stage(Dash.Applications.get_application!(deal_rec.id)))
              if now_stage != "Pool Intake", do: Dash.Automation.Runner.run(deal_rec.id, now_stage)
            rescue
              _ -> :ok
            end
            Process.put(:da_deal_moved, deal_moved)
          end

          Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(inspected)
          summary = Map.put(summary, "deal_moved_to_pool_review", Process.get(:da_deal_moved, false))
          summary = Map.put(summary, "render_component", case_summary_render.(summary))
          case Dash.MetaFlows.Extensions.StepSummary.terminal_result(summary) do
            {:completed, done} when docs_issues > 0 -> {:failed, done}
            {:completed, done} when move_errors != [] -> {:failed, done}
            other -> other
          end
        end
      ]

      [[load_deal_step, inspect_step] ++ row_steps ++ [attach_step, summary_step], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
