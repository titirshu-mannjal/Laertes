# MF1 DA Tape Intake - <ORIG>   (one copy per originator; DA-Build-Plan.md s7.3, s7.4). Status: DRAFT, no runtime proof.
#
# Base: meta-flows/csv_application_creation/demo_v2_test_secured_bulk_application_creation.exs (CSV precedent).
# Kept from the precedent: inputs/csv_config/workflow_config/orchestrator bindings, inspect_csv -> create_case_<n> -> summarize steps,
# CSVExtractor.inspect_csv / create_case / summarize_cases, StepSummary.terminal_result, the `application_template` /
# `payload_template` mechanism, and the `with_render` / `list` render helpers (Borrower row removed, plan s7.4 "Renders").
# Executor: Dash.Automation.Workflows.Executors.DAG (precedent uses the DAGExecutor wrapper; MCP workflow-dag.json `compatibility`).
#
# Deployment: the two product ids are set from STATUS.md (verify per instance). Placeholder replaced once per originator:
#   __ORIG__             originator code (also the loan branch_name)
#
# PROVE items (plan s4): S3a/b load + compute, S3c disbursal_details / property_info creation via payload template,
# S3d 1,000 rows, S3e duplicate lender_unique_id, S4a status write on another application, `get_current_stage` on a listed application,
# `@input.(["computed", ...])` reads from the modified workflow inputs, Money unit.
# UNVERIFIED in this repository: the exact shape of a `row_entry` returned by CSVExtractor.inspect_csv (no contract is captured).
# All reads of tape values go through the single accessor `col` below. S3 must confirm it with get_meta_flow_run_debug.
#
# Originator validation is not part of this program (decision 6 Oct 2026): load_deal does not check an originator review task.

inputs = [
  [:form, "deal", "Deal", [["deal_code", "Deal code", "string"], ["declared_rows", "Declared rows", "number"], ["declared_pos", "Declared total POS (₹)", "number"]]],
  [:form, "tape", "Tape", [["files", "Pool tape CSV", "files"]]]
]

# MetaFlow run roles (spec-meta_flow.json run_permissions); bound through metaflow_user_roles by the instance admin.
# DA Program Map: buyer ops runs MF1 (task D-T4).
roles = [["buyer_ops", ["view", "create", "retry"]]]

# Every tape-derived string and every computed value is printed from the strings-only `computed` map (plan s7.3 "Escaping").
# Values are pre-escaped with Jason, so they sit inside the template's existing quotes.
application_template = ~S"""
{
  "product_id": "34186813-79d8-4e83-a4ae-42492b60f5b6",
  "lender_unique_id": "<%= @input.(["computed", "lender_unique_id"]) %>",
  "status": "<%= @input.(["computed", "status"]) %>",
  "priority": "Medium",
  "primary_borrower": "<%= @input.(["computed", "borrower_name"]) %>",
  "branch_name": "__ORIG__",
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
    "replaces": "<%= @input.(["computed", "replaces"]) %>",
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

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, workflow_state, _application ->
      csv_config = unquote(Macro.escape(csv_config))
      orig = "__ORIG__"
      deal_product_id = "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b"
      pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
      lock_ttl_minutes = 30
      inspect_result = get_in(workflow_state || %{}, ["steps", "inspect_csv", "result"]) || %{}
      rows = Map.get(inspect_result, "rows", [])
      product_id = pool_product_id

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
          ["Failed", Map.get(summary, "failed", 0)]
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

      parse_date = fn s ->
        case Date.from_iso8601(to_string(s)) do
          {:ok, d} -> d
          _ -> nil
        end
      end

      jenc = fn v -> v |> to_string() |> Jason.encode!() |> String.slice(1..-2//1) end

      pad3 = fn n -> n |> Integer.to_string() |> String.pad_leading(3, "0") end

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
          {:error, "another MetaFlow run holds the deal lock"}
        else
          case merge_udfd.(deal, %{"mf_run_lock" => "#{run_id}|#{DateTime.to_iso8601(now)}"}, %{}) do
            {:ok, d} -> {:ok, d}
            other -> {:error, "lock write failed: #{inspect(other)}"}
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
        "ladakh", "lakshadweep", "puducherry"
      ]
      loan_types = %{"home" => "Home", "lap" => "LAP", "bl" => "BL", "pl" => "PL"}
      bureaus = %{"cibil" => "CIBIL", "equifax" => "Equifax", "crif" => "CRIF", "experian" => "Experian", "crif high mark" => "CRIF"}

      # ---- steps ---------------------------------------------------------------------------------------
      load_deal_step = [
        "load_deal",
        "Load Deal",
        [[]],
        fn wi, _step_results, _message, ctx ->
          refuse = fn reason -> {:failed, %{"ok" => false, "reason" => reason, "render_component" => list.("Deal check", [["Refused", reason]])}} end
          deal_code = get_in(wi, ["deal", "deal_code"]) |> to_string() |> String.trim()
          prefix = "DA-#{orig}-"
          seq_text = String.replace_prefix(deal_code, prefix, "")
          seq =
            if String.starts_with?(deal_code, prefix) and String.length(seq_text) == 3 do
              case Integer.parse(seq_text) do
                {n, ""} when n > 0 -> n
                _ -> nil
              end
            end

          with {:seq, true} <- {:seq, not is_nil(seq)},
               {:deal, {:ok, deal}} <- {:deal, lookup.(deal_code, deal_product_id)} do
            udfd = udfd_of.(deal)
            stage = Dash.Applications.get_current_stage(deal)
            policy_task = Dash.Repo.get_by(Dash.Applications.Task, application_id: deal.id, stage_name: "Originator Evaluation", stub: "originator_evaluation")
            previous = if seq > 1, do: lookup.("DA-#{orig}-#{pad3.(seq - 1)}", deal_product_id), else: {:ok, :first}

            cond do
              to_string(deal.branch_name) != orig -> refuse.("Deal branch_name is not this originator")
              stage not in ["Pool Intake", "Pool Review"] -> refuse.("Deal is in stage #{inspect(stage)}; expected Pool Intake or Pool Review")
              is_nil(policy_task) or policy_task.checked != true -> refuse.("Originator Evaluation task (D-T3) is missing or not approved")
              Map.get(udfd, "deal_code") != deal.lender_unique_id -> refuse.("deal_code UDF differs from the deal's lender_unique_id")
              match?({:error, _}, previous) or previous == :none -> refuse.("Previous deal DA-#{orig}-#{pad3.(seq - 1)} does not exist (no gaps allowed)")
              true ->
                case take_lock.(deal, ctx.run_id) do
                  {:error, reason} ->
                    refuse.(reason)

                  {:ok, locked} ->
                    higher =
                      Stream.iterate(seq + 1, &(&1 + 1))
                      |> Stream.take_while(fn s -> lookup.("DA-#{orig}-#{pad3.(s)}", deal_product_id) != :none end)
                      |> Enum.take(500)
                    lower = if seq > 1, do: Enum.to_list(1..(seq - 1)), else: []
                    limit = fn k -> to_string(Map.get(udfd, k) || "") end
                    {:ok,
                     %{
                       "ok" => true,
                       "deal_id" => to_string(locked.id),
                       "deal_code" => deal_code,
                       "seq" => seq,
                       "stage" => stage,
                       "other_seqs" => lower ++ higher,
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
            {:seq, false} -> refuse.("deal_code must look like #{prefix}001")
            {:deal, {:error, reason}} -> refuse.(reason)
            {:deal, :none} -> refuse.("Deal #{deal_code} not found in this originator's DA Deal product")
          end
        end
      ]

      deal_ok = fn sr -> get_in(sr, ["load_deal", "ok"]) == true end

      inspect_step = [
        "inspect_csv",
        "Inspect Pool Tape",
        [["load_deal"], fn _wi, sr, _ctx -> deal_ok.(sr) end],
        fn wi, step_results, _message, ctx ->
          deal = Map.get(step_results, "load_deal", %{})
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
              fail.("Tape inspection crashed: #{message}")

            {:ok, result} ->
              entries = Map.get(result, "rows", [])
              ids = Enum.map(entries, fn e -> col.(e, "loan_id") end)
              declared_rows = num.(get_in(wi, ["deal", "declared_rows"]))
              declared_pos = num.(get_in(wi, ["deal", "declared_pos"]))
              pos_sum = entries |> Enum.map(fn e -> num.(col.(e, "pos_at_cutoff")) || 0.0 end) |> Enum.reduce(0.0, &(&1 + &2))

              cond do
                Enum.any?(ids, &(&1 == "")) -> fail.("I1: a row has no loan_id")
                length(ids) != length(Enum.uniq(ids)) -> fail.("I1: loan_id is not unique in the file")
                is_nil(declared_rows) or is_nil(declared_pos) -> fail.("Declared rows and declared total POS are required")
                length(entries) != round(declared_rows) -> fail.("Row count #{length(entries)} differs from declared #{round(declared_rows)}")
                abs(pos_sum - declared_pos) > 1.0 -> fail.("POS total #{Float.round(pos_sum, 2)} differs from declared #{declared_pos}")
                true -> {:ok, Map.merge(result, %{"ok" => true, "render_component" => csv_inspect_render.(result)})}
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
            fn wi, step_results, _message, _ctx ->
              deal = Map.get(step_results, "load_deal", %{})
              limits = Map.get(deal, "limits", %{})
              deal_code = Map.get(deal, "deal_code")
              seq = Map.get(deal, "seq")
              loan_id = col.(row_entry, "loan_id")
              key = "#{orig}-#{pad3.(seq)}-#{loan_id}"
              cut = parse_date.(Map.get(deal, "cut_off_date"))
              share = Map.get(deal, "assigned_share_pct")
              fail_row = fn reason -> {:error, with_render.(%{"status" => "failed", "error" => reason, "loan_id" => loan_id, "loan_key" => key}, case_row_render.(%{"status" => "failed", "error" => reason, "loan_id" => loan_id})) } end

              # I2: not Shortlisted, Selected or Assigned in any other deal of this originator.
              other_issue =
                Enum.find_value(Map.get(deal, "other_seqs", []), fn s ->
                  case lookup.("#{orig}-#{pad3.(s)}-#{loan_id}", pool_product_id) do
                    {:ok, loan} ->
                      st = Map.get(loan, :status) || Map.get(loan, "status")
                      if st in ["Shortlisted", "Selected", "Assigned"], do: "I2: already #{st} in deal seq #{pad3.(s)}", else: nil
                    {:error, reason} -> "I2: lookup error (#{reason})"
                    :none -> nil
                  end
                end)

              existing = lookup.(key, pool_product_id)

              correction? = match?({:ok, _}, existing) and (Map.get(elem(existing, 1), :status) || Map.get(elem(existing, 1), "status")) == "Data missing"

              cond do
                Map.get(deal, "stage") == "Pool Review" and not correction? ->
                  fail_row.("In Pool Review only Data missing corrections are accepted")
                other_issue != nil -> fail_row.(other_issue)
                match?({:error, _}, existing) -> fail_row.(elem(existing, 1))
                match?({:ok, _}, existing) and (Map.get(elem(existing, 1), :status) || Map.get(elem(existing, 1), "status")) != "Data missing" ->
                  fail_row.("Loan already exists with status #{inspect(Map.get(elem(existing, 1), :status))}; not replaced")
                true ->
                  # ---- Integrity I3-I8 and the rule set from DA_Demo_Sample_Cases_20/00_POOL_FILES/Case_Index.xlsx, tab 'Rule set':
                  # L1 L2 L3 L3A L4 L6 L7 L8 L9 L11 L13 S1 S2 BN, each HARD or SOFT. Strict dates; nothing here raises. ----
                  sanctioned = num.(col.(row_entry, "sanctioned_amount"))
                  pos = num.(col.(row_entry, "pos_at_cutoff"))
                  disb = parse_date.(col.(row_entry, "disbursal_date"))
                  tenure = num.(col.(row_entry, "tenure_months"))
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
                      "Y" -> "Y"
                      "N" -> "N"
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
                    secured_raw == "true" -> true
                    secured_raw == "false" -> false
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
                      {bad_dates != [] or is_nil(loan_type) or is_nil(bureau) or mode == "" or frequency == "", "I7: a date does not parse, or loan_type, bureau_name, collection_mode or repayment_frequency is not allowed"},
                      {is_nil(tape_cut) or is_nil(cut) or Date.compare(tape_cut, cut) != :eq, "I8: tape cutoff_date differs from the deal cut-off date"}
                    ]
                    |> Enum.filter(fn {bad, _} -> bad end)
                    |> Enum.map(fn {_, msg} -> msg end)

                  # {code, severity, input_missing?, failed?, text}
                  rules = [
                    {"L1", "HARD", is_nil(overdue) or is_nil(lim.("lim_max_overdue_rs")), overdue != nil and lim.("lim_max_overdue_rs") != nil and overdue > lim.("lim_max_overdue_rs"), "Not overdue at cut-off: overdue Rs #{show.(overdue)}, DPD #{show.(current_dpd)}"},
                    {"L2", "SOFT", is_nil(max_dpd) or is_nil(lim.("lim_max_dpd_history")), max_dpd != nil and lim.("lim_max_dpd_history") != nil and max_dpd > lim.("lim_max_dpd_history"), "Max DPD since inception <= #{show.(lim.("lim_max_dpd_history"))}: max DPD #{show.(max_dpd)}"},
                    {"L3", "HARD", is_nil(tenure) or is_nil(lim.("lim_min_mhp_months")) or (tenure > 24 and is_nil(mhp) and cersai_raw != ""), tenure != nil and tenure > 24 and lim.("lim_min_mhp_months") != nil and (is_nil(mhp) or mhp < lim.("lim_min_mhp_months")), "MHP: >= #{show.(lim.("lim_min_mhp_months"))} months from CERSAI registration (tenure > 24 m): #{show.(mhp)} months"},
                    {"L3A", "SOFT", is_nil(mob) or is_nil(lim.("lim_min_mob_months")), mob != nil and lim.("lim_min_mob_months") != nil and mob < lim.("lim_min_mob_months"), "Seasoning: >= #{show.(lim.("lim_min_mob_months"))} months on book: MOB #{show.(mob)}"},
                    {"L4", "SOFT", is_nil(tenure) or is_nil(lim.("lim_max_tenure_months")), tenure != nil and lim.("lim_max_tenure_months") != nil and tenure > lim.("lim_max_tenure_months"), "Original tenure <= #{show.(lim.("lim_max_tenure_months"))} months: #{show.(tenure)}"},
                    {"L6", "SOFT", frequency == "", frequency != "" and frequency != "Monthly", "Monthly repayment: #{frequency}"},
                    {"L7", "HARD", restructured == "", restructured == "Y", "Not restructured: #{restructured}"},
                    {"L8", "HARD", asset_class == "", asset_class != "" and asset_class != "standard", "Standard asset: #{col.(row_entry, "asset_classification")}"},
                    {"L9", "HARD", kyc == "", kyc != "" and kyc != "verified", "KYC verified: #{col.(row_entry, "kyc_status")}"},
                    {"L11", "SOFT", fully_disbursed == "", fully_disbursed == "N", "Fully disbursed: #{fully_disbursed}"},
                    {"L13", "HARD", is_nil(pos), pos != nil and pos <= 0, "Live loan (POS > 0): POS #{show.(pos)}"},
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

                  replace_old = match?({:ok, _}, existing)
                  raw = %{
                    "lender_unique_id" => key, "orig_loan_id" => loan_id, "deal_code" => deal_code, "cut_off_date" => Map.get(deal, "cut_off_date"),
                    "assigned_share_pct" => share, "mob_months" => if(is_nil(mob), do: "", else: mob),
                    "screening_result" => screening_result,
                    "integrity_issues" => Enum.join(integrity, "; "),
                    "failed_rules" => failed |> Enum.map(fn {r, _, _, _, _} -> r end) |> Enum.join("; "),
                    "fail_reasons" =>
                      ((failed |> Enum.map(fn {r, sev, _, _, why} -> "#{r} (#{sev}) #{why}" end)) ++
                         (missing |> Enum.map(fn {r, _, _, _, _} -> "#{r}: data missing" end)) ++
                         (if secured == false, do: ["S1/S2: N/A: unsecured"], else: []))
                      |> Enum.join("; "),
                    "status" => status,
                    "replaces" => if(replace_old, do: to_string(elem(existing, 1).id), else: ""),
                    "secured_bool" => (cond do
                      secured == true -> "true"
                      secured == false -> "false"
                      true -> ""
                    end),
                    "collection_mode" => mode,
                    "repayment_frequency" => frequency,
                    "loan_type_mapped" => loan_type || "",
                    "credit_bureau" => bureau || "",
                    "disbursal_date" => if(is_nil(disb), do: "", else: Date.to_iso8601(disb))
                  }
                  raw = Enum.reduce(limits, raw, fn {k, v}, acc -> Map.put(acc, k, v) end)
                  tape_headers = csv_config.required_columns -- ["disbursal_date"]
                  numeric_headers = ["sanctioned_amount", "roi_pct", "tenure_months", "emi", "pos_at_cutoff", "collateral_value", "pincode", "bureau_score", "overdue_at_cutoff", "max_dpd_since_inception", "bounces_last_12m", "current_dpd", "ltv_at_sanction_pct"]
                  raw =
                    Enum.reduce(tape_headers, raw, fn h, acc ->
                      value = col.(row_entry, h)
                      value =
                        cond do
                          h in date_fields and h in bad_dates -> ""
                          h in numeric_headers and value != "" and is_nil(num.(value)) -> ""
                          true -> value
                        end
                      Map.put_new(acc, h, value)
                    end)
                  computed = Map.new(raw, fn {k, v} -> {k, jenc.(v)} end)

                  case Dash.MetaFlows.Extensions.CSVExtractor.create_case(row_entry, Map.put(wi, "computed", computed), csv_config) do
                    {:ok, result} ->
                      # Create first, then archive the replaced loan (plan s7.4 step 3).
                      archived = if replace_old, do: merge_udfd.(elem(existing, 1), %{"superseded_by" => key}, %{archived: true}), else: {:ok, nil}
                      result = Map.merge(normalize_result.(result), %{"loan_id" => loan_id, "loan_key" => key, "loan_status" => status})
                      case archived do
                        {:ok, _} ->
                          {:ok, with_render.(result, case_row_render.(result))}

                        other ->
                          result = Map.merge(result, %{"status" => "failed", "error" => "created, but archiving the old loan failed: #{inspect(other)}"})
                          {:error, with_render.(result, case_row_render.(result))}
                      end

                    {:error, result} ->
                      result = Map.merge(normalize_result.(result), %{"loan_id" => loan_id, "loan_key" => key})
                      {:error, with_render.(result, case_row_render.(result))}
                  end
              end
            end
          ]
        end)

      row_step_ids = Enum.map(row_steps, fn [step_id | _rest] -> step_id end)
      summary_dependencies = if row_step_ids == [], do: ["inspect_csv"], else: row_step_ids

      summary_step = [
        "summarize_pool_tape",
        "Summarize Pool Tape",
        [summary_dependencies],
        fn wi, step_results, _message, _ctx ->
          deal = Map.get(step_results, "load_deal", %{})
          inspected = Map.get(step_results, "inspect_csv", %{})
          results =
            step_results
            |> Enum.filter(fn {step_id, _} -> String.starts_with?(step_id, "create_case_") end)
            |> Enum.map(fn {_, result} -> result end)
          summary = Dash.MetaFlows.Extensions.CSVExtractor.summarize_cases(inspected, results)

          deal_rec = if Map.get(deal, "deal_id"), do: Dash.Applications.get_application!(Map.get(deal, "deal_id")), else: nil

          if deal_rec != nil do
            udfd = udfd_of.(deal_rec)
            seq = Map.get(deal, "seq")
            # loan_keys: every row of the file whose non-archived loan now exists with this deal_code (plan s7.4 Summary).
            present =
              inspected
              |> Map.get("rows", [])
              |> Enum.map(fn e -> "#{orig}-#{pad3.(seq)}-#{col.(e, "loan_id")}" end)
              |> Enum.filter(fn k ->
                case lookup.(k, pool_product_id) do
                  {:ok, loan} -> Map.get(udfd_of.(loan), "deal_code") == Map.get(deal, "deal_code")
                  _ -> false
                end
              end)
            existing_keys = udfd |> Map.get("loan_keys") |> to_string() |> String.split("\n", trim: true) |> Enum.map(&String.trim/1)
            all_keys = Enum.uniq(existing_keys ++ present)
            changes = %{"loan_keys" => Enum.join(all_keys, "\n"), "mf_run_lock" => ""}
            changes =
              if Map.get(udfd, "pool_rows_declared") in [nil, ""] do
                Map.merge(changes, %{
                  "pool_rows_declared" => get_in(wi, ["deal", "declared_rows"]),
                  "pool_pos_declared_rs" => get_in(wi, ["deal", "declared_pos"])
                })
              else
                changes
              end
            merge_udfd.(deal_rec, changes, %{})
          end

          Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(inspected)
          summary = Map.put(summary, "render_component", case_summary_render.(summary))
          Dash.MetaFlows.Extensions.StepSummary.terminal_result(summary)
        end
      ]

      [[load_deal_step, inspect_step] ++ row_steps ++ [summary_step], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.Executors.DAG,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
