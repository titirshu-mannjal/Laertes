# MF3 DA Pool Decision   (one per instance; DA-Build-Plan.md s7.6, s7.7). Status: DRAFT, no runtime proof.
#
# Base: the same MetaFlow skeleton as MF1 (inputs/roles/workflow_config/orchestrator, DAG executor, StepSummary).
# Task creation: Dash.Applications.AssignmentManager.create_task_from_config(config, deal, stage, force_task_origin: :events)
#   with the 10-item config of ardent_ubl/events/deviations_handling_event.exs l.390-408 (S4b). The documented alternative
#   ensure_event_task_from_config/3 (MCP spec-event.json syntax.task_helper) is used only if S4b shows the first fails.
# Attachment to the Deal: reload with get_application!, merge `attachments`, Repo.update (B SBL/Sarvam cam_pdf_extraction_workflow.exs
#   l.1419-1490); content upload by Dash.Integrations.Utils.FileUtils.upload_content_attachment/3 (MCP file-handling.json, DOCUMENTED; S5).
# Writes: Dash.Repo.update(Ecto.Changeset.change(app, %{status: ..., udfd: merged})) (Sarvam l.7270-7276 pattern; S4a/S4d).
#
# Deployment placeholders: 03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b, 34186813-79d8-4e83-a4ae-42492b60f5b6.
# Modes built: Preview shortlist, Apply shortlist, Preview final, Apply final, Assign, Re-export.
# Not built (open questions, plan s10): R7 minimum-holding-period check and the `planned_transfer_date` input (Q3 unanswered);
#   the one-third due-diligence route and its retention rule (Q15; that route is refused); mode `Check deal` (fallback F2, only if S2 fails).
#
# PROVE (plan s4): S1 maker != checker enforcement (enforced here regardless), S3 Money unit and entity reads, S4a status write,
# S4b task helper, S4c Task get_by / maker_id / checker_id, S4e `Dash.Repo.preload(loan, :queries)` and its `status`, S5 file attach,
# the CSV `row_entry` shape for the exceptions file (UNVERIFIED, read through `col`).
# Originator validation is not part of this program: no originator review task is checked.

inputs = [
  [:form, "deal", "Deal", [
    ["deal_code", "Deal code", "string"],
    ["mode", "Mode", ["options", ["Preview shortlist", "Apply shortlist", "Preview final", "Apply final", "Assign", "Re-export"]]]
  ]],
  [:form, "exceptions", "Exceptions", [["files", "Exceptions CSV", "files"]]]
]

# DA Program Map: credit analyst runs waive / to_dd style decisions at D-T5, buyer ops runs the freeze at D-T7.
roles = [["credit_analyst", ["view", "create"]], ["buyer_ops", ["view", "create", "retry"]]]

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      deal_product_id = "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b"
      pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
      lock_ttl_minutes = 30

      list = fn title, rows -> ["list", [title, rows]] end
      udfd_of = fn rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{} end
      field = fn rec, k -> Map.get(rec, k) || Map.get(rec, Atom.to_string(k)) end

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

      # Money -> rupees (Muthoot HF/udc.exs l.10036-10046), then integer paise. Unit PROVE (S3).
      money_to_rupees = fn value ->
        case value do
          %Money{} = m ->
            case m.amount do
              amount when is_integer(amount) -> amount / 100.0
              amount when is_float(amount) -> amount * 1.0
              _ -> nil
            end
          %{amount: amount} when is_integer(amount) -> amount / 100.0
          %{"amount" => amount} when is_integer(amount) -> amount / 100.0
          %{amount: amount} when is_float(amount) -> amount * 1.0
          %{"amount" => amount} when is_float(amount) -> amount * 1.0
          n when is_integer(n) -> n / 100.0
          n when is_float(n) -> n
          _ -> nil
        end
      end
      money_paise = fn v -> case money_to_rupees.(v) do nil -> nil; r -> round(r * 100) end end
      rupee_text = fn paise -> "#{div(paise, 100)}.#{paise |> rem(100) |> Integer.to_string() |> String.pad_leading(2, "0")}" end

      first = fn
        [h | _] -> h
        _ -> nil
      end

      col = fn row_entry, name ->
        candidates = [row_entry, Map.get(row_entry, "row"), Map.get(row_entry, "values"), Map.get(row_entry, "columns")]
        value = Enum.find_value(candidates, fn m -> if is_map(m), do: Map.get(m, name), else: nil end)
        if is_nil(value), do: "", else: value |> to_string() |> String.trim()
      end

      lookup = fn key, prod ->
        case Dash.Applications.list_applications(%{filters: [%{field: :lender_unique_id, op: :==, value: key}], page_size: 100}) do
          {:ok, {apps, _meta}} ->
            matches = Enum.filter(apps, fn a -> to_string(a.product_id) == prod and a.archived == false end)
            case matches do
              [one] -> {:ok, one}
              [] -> :none
              many -> {:error, "#{length(many)} matches for #{key}"}
            end
          other -> {:error, "lookup failed: #{inspect(other)}"}
        end
      end

      merge_udfd = fn rec, changes, extra ->
        Dash.Repo.update(Ecto.Changeset.change(rec, Map.merge(%{udfd: Map.merge(udfd_of.(rec), changes)}, extra)))
      end

      stage_of = fn deal ->
        try do
          Dash.Applications.get_current_stage(deal)
        rescue
          _ -> Dash.Applications.get_current_stage(Dash.Applications.get_application!(deal.id))
        end
      end

      task_of = fn deal, stage, stub ->
        Dash.Repo.get_by(Dash.Applications.Task, application_id: deal.id, stage_name: stage, stub: stub)
      end

      # Approved by a different user than the task's maker (plan s7.6 Apply shortlist step 2).
      approved = fn task -> not is_nil(task) and task.checked == true and not is_nil(task.checker_id) and task.checker_id != task.maker_id end

      csv_escape = fn v ->
        s = if is_nil(v), do: "", else: to_string(v)
        if String.contains?(s, [",", "\"", "\n", "\r"]), do: "\"" <> String.replace(s, "\"", "\"\"") <> "\"", else: s
      end

      sha6 = fn text -> :crypto.hash(:sha256, text) |> Base.encode16(case: :lower) |> binary_part(0, 6) end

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

      # Create the approval task unless the same stub already exists (identical re-preview creates none).
      ensure_task = fn deal, stage, stub, name, desc ->
        case task_of.(deal, stage, stub) do
          nil ->
            config = [
              9999, stub, name, desc, "assessment",
              ["maker:role:da_credit_analyst", "checker:role:da_credit_head"],
              [], [], "2d", %{task_origin: :events, disable_user_actions: false}
            ]
            result = Dash.Applications.AssignmentManager.create_task_from_config(config, deal, stage, force_task_origin: :events)
            # The return value is UNVERIFIED (the precedent discards it): confirm by reading the task back.
            if is_nil(task_of.(deal, stage, stub)), do: {:error, "task #{stub} was not created (#{inspect(result)})"}, else: {:ok, "created"}
          _ -> {:ok, "reused"}
        end
      end

      preload_loan = fn loan -> Dash.Repo.preload(loan, [:queries, :disbursal_details]) end
      preload_export = fn loan ->
        Dash.Repo.preload(loan, [:sanction_details, :disbursal_details, :property_info,
                                 sole_proprietorships: [:current_address, :sole_proprietorship_credit_info]])
      end

      # pos in paise: disbursal_details[0].principal_outstanding, else udfd pos_at_cutoff (fallback F3c).
      pos_paise_of = fn loan ->
        from_entity =
          case field.(loan, :disbursal_details) do
            l when is_list(l) -> case first.(l) do nil -> nil; d -> money_paise.(field.(d, :principal_outstanding)) end
            _ -> nil
          end
        from_entity || case num.(Map.get(udfd_of.(loan), "pos_at_cutoff")) do nil -> nil; r -> round(r * 100) end
      end

      open_queries = fn loan ->
        case field.(loan, :queries) do
          qs when is_list(qs) -> Enum.count(qs, fn q -> (field.(q, :status) || "Open") != "Closed" end)
          _ -> :unknown
        end
      end

      status_of = fn loan -> field.(loan, :status) end

      # Money share of one loan, integer paise, half-up (plan s7.6 totals).
      bank_share = fn share_bp, pos -> div(share_bp * pos + 5_000, 10_000) end

      pad3 = fn n -> n |> Integer.to_string() |> String.pad_leading(3, "0") end

      # Other deal seqs of this originator: all lower seqs and every higher seq until one is not found. Computed once per run.
      other_seqs = fn orig, seq ->
        higher =
          Stream.iterate(seq + 1, &(&1 + 1))
          |> Stream.take_while(fn s -> lookup.("DA-#{orig}-#{pad3.(s)}", deal_product_id) != :none end)
          |> Enum.take(500)
        lower = if seq > 1, do: Enum.to_list(1..(seq - 1)), else: []
        lower ++ higher
      end

      other_deal_issue = fn seqs, orig, loan_id ->
        # I2 re-check: not Shortlisted/Selected/Assigned in any other deal of this originator.
        Enum.find_value(seqs, fn s ->
          case lookup.("#{orig}-#{pad3.(s)}-#{loan_id}", pool_product_id) do
            {:ok, l} -> if status_of.(l) in ["Shortlisted", "Selected", "Assigned"], do: "#{loan_id}: #{status_of.(l)} in deal seq #{pad3.(s)}", else: nil
            {:error, r} -> "#{loan_id}: #{r}"
            :none -> nil
          end
        end)
      end

      build_export = fn deal, loans, share_pct, utr, assigned_on, version, paid ->
        udfd = udfd_of.(deal)
        # Each Assigned loan's consideration = bank share + residual on the largest-POS loan (tie: lowest orig_loan_id).
        share_bp = round(share_pct * 100)
        shares = Enum.map(loans, fn l -> {l, bank_share.(share_bp, l.pos)} end)
        residual = paid - (shares |> Enum.map(&elem(&1, 1)) |> Enum.sum())
        biggest = shares |> Enum.sort_by(fn {l, _} -> {-l.pos, l.orig_id} end) |> first.()
        header = ~w(deal_code originator_code cut_off_date assignment_date assigned_share_pct utr agreement_reference orig_loan_id borrower_name loan_type secured sanctioned_amount disbursal_date rate_of_interest tenure_months residual_tenure_months emi repayment_frequency next_due_date collection_mode pos_at_cutoff bank_share_pos originator_share_pos consideration day_count_basis appropriation_order charges_split_note state district pincode bureau_score collateral_value)
        rows =
          shares
          |> Enum.sort_by(fn {l, _} -> l.orig_id end)
          |> Enum.map(fn {l, share} ->
            consideration = if biggest != nil and elem(biggest, 0).id == l.id, do: share + residual, else: share
            rec = l.rec
            lu = udfd_of.(rec)
            sd = first.(List.wrap(field.(rec, :sanction_details)))
            dd = first.(List.wrap(field.(rec, :disbursal_details)))
            pi = first.(List.wrap(field.(rec, :property_info)))
            sp = first.(List.wrap(field.(rec, :sole_proprietorships)))
            addr = if sp, do: field.(sp, :current_address), else: nil
            ci = if sp, do: first.(List.wrap(field.(sp, :sole_proprietorship_credit_info))), else: nil
            tenure = if sd, do: field.(sd, :tenure), else: nil
            mob = Map.get(lu, "mob_months")
            residual_tenure = with t when not is_nil(t) <- num.(tenure), m when not is_nil(m) <- num.(mob), do: round(t - m)
            money_cell = fn v -> case money_paise.(v) do nil -> ""; p -> rupee_text.(p) end end
            # Entity first, then the F3c fallback in the loan's udfd.
            disb_cell =
              case dd && field.(dd, :disbursal_date) do
                %Date{} = d -> Date.to_iso8601(d)
                %DateTime{} = d -> d |> DateTime.to_date() |> Date.to_iso8601()
                %NaiveDateTime{} = d -> d |> NaiveDateTime.to_date() |> Date.to_iso8601()
                v when is_binary(v) and v != "" -> v
                _ -> to_string(Map.get(lu, "disbursal_date") || "")
              end
            collateral_cell =
              case pi && money_cell.(field.(pi, :final_collateral_value)) do
                c when is_binary(c) and c != "" -> c
                _ -> to_string(Map.get(lu, "collateral_value") || "")
              end
            [
              Map.get(udfd, "deal_code"), to_string(field.(deal, :branch_name)), Map.get(udfd, "cut_off_date"), assigned_on,
              Map.get(udfd, "assigned_share_pct") || share_pct, utr, Map.get(udfd, "stamp_reference"),
              l.orig_id, field.(rec, :primary_borrower), if(sd, do: field.(sd, :loan_type), else: ""), if(sd, do: field.(sd, :secured), else: ""),
              if(sd, do: money_cell.(field.(sd, :loan_amount)), else: ""),
              disb_cell,
              if(sd, do: field.(sd, :rate_of_interest), else: ""), tenure, residual_tenure,
              if(sd, do: money_cell.(field.(sd, :installment)), else: ""),
              Map.get(lu, "repayment_frequency"), Map.get(lu, "next_due_date"), Map.get(lu, "collection_mode"),
              rupee_text.(l.pos), rupee_text.(share), rupee_text.(l.pos - share), rupee_text.(consideration),
              Map.get(udfd, "day_count_basis"), Map.get(udfd, "appropriation_order"), Map.get(udfd, "charges_split_note"),
              if(addr, do: field.(addr, :state), else: ""), if(addr, do: field.(addr, :district), else: ""), if(addr, do: field.(addr, :pincode), else: ""),
              if(ci, do: field.(ci, :credit_score), else: ""), collateral_cell
            ]
          end)
        content = ([header] ++ rows) |> Enum.map(fn r -> r |> Enum.map(csv_escape) |> Enum.join(",") end) |> Enum.join("\r\n")
        content = content <> "\r\n"
        sum_consideration = shares |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> Kernel.+(residual)
        name = "lms_export_#{Map.get(udfd, "deal_code")}_v#{version}.csv"
        {name, content, length(rows), shares |> Enum.map(fn {l, _} -> l.pos end) |> Enum.sum(), sum_consideration, residual}
      end

      attach_to_deal = fn deal_id, name, content ->
        new = Dash.Integrations.Utils.FileUtils.upload_content_attachment(content, name, "text/csv")
        deal = Dash.Applications.get_application!(deal_id)
        merged = Map.merge(Map.get(deal, :attachments) || %{}, new)
        Dash.Repo.update(Ecto.Changeset.change(deal, %{attachments: merged}))
      end

      main_step = [
        "decide",
        "Pool Decision",
        [[]],
        fn wi, _step_results, _message, ctx ->
          mode = get_in(wi, ["deal", "mode"])
          deal_code = get_in(wi, ["deal", "deal_code"]) |> to_string() |> String.trim()
          refuse = fn reason ->
            {:failed, %{"ok" => false, "reason" => reason, "render_component" => list.("Pool decision", [["Refused", reason]])}}
          end

          # 1. Load the deal (plan s7.6 step 1: MF1 load_deal checks 1-3, no stage rule here, lock taken in step 3).
          deal_lookup = lookup.(deal_code, deal_product_id)
          case deal_lookup do
            {:ok, deal0} ->
              orig = to_string(deal0.branch_name)
              prefix = "DA-#{orig}-"
              seq_text = String.replace_prefix(deal_code, prefix, "")
              seq = case Integer.parse(seq_text) do {n, ""} when n > 0 -> n; _ -> nil end
              udfd0 = udfd_of.(deal0)
              stage = stage_of.(deal0)
              policy_task = task_of.(deal0, "Originator Evaluation", "originator_evaluation")
              required_stage =
                case mode do
                  m when m in ["Preview shortlist", "Apply shortlist"] -> ["Pool Review"]
                  m when m in ["Preview final", "Apply final"] -> ["Pool Review"]
                  "Assign" -> ["Final Cut", "Executed"]
                  "Re-export" -> ["Executed"]
                  _ -> []
                end

              cond do
                is_nil(seq) -> refuse.("deal_code does not look like #{prefix}001")
                Map.get(udfd0, "deal_code") != deal0.lender_unique_id -> refuse.("deal_code UDF differs from the deal's lender_unique_id")
                is_nil(policy_task) or policy_task.checked != true -> refuse.("Originator Evaluation task (D-T3) is missing or not approved")
                stage not in required_stage -> refuse.("Mode #{mode} needs stage #{Enum.join(required_stage, " or ")}; deal is in #{inspect(stage)}")
                Map.get(udfd0, "dd_route") != "All loans loan-level" -> refuse.("One-third route not built; Q15")
                true ->
                  case take_lock.(deal0, ctx.run_id) do
                    {:error, reason} -> refuse.(reason)
                    {:ok, deal} ->
                      try do
                        udfd = udfd_of.(deal)
                        seqs = other_seqs.(orig, seq)
                        share_pct = num.(Map.get(udfd, "assigned_share_pct"))
                        keys = udfd |> Map.get("loan_keys") |> to_string() |> String.split("\n", trim: true) |> Enum.map(&String.trim/1)

                        # 4. Load loans: a key that is not found is reported, never skipped silently.
                        loaded = Enum.map(keys, fn k -> {k, lookup.(k, pool_product_id)} end)
                        missing = for {k, r} <- loaded, not match?({:ok, _}, r), do: k
                        loans =
                          for {k, {:ok, rec}} <- loaded do
                            rec = preload_loan.(rec)
                            u = udfd_of.(rec)
                            %{id: rec.id, key: k, rec: rec, udfd: u, orig_id: Map.get(u, "orig_loan_id") || k, status: status_of.(rec), pos: pos_paise_of.(rec)}
                          end
                        no_pos = for l <- loans, is_nil(l.pos), do: l.orig_id
                        loans = Enum.reject(loans, &is_nil(&1.pos))
                        report = fn rows -> rows ++ [["Loans not found", Enum.join(missing, ", ")], ["Loans without POS", Enum.join(no_pos, ", ")]] end
                        done = fn rows -> {:completed, %{"ok" => true, "render_component" => list.("Pool decision: #{mode}", report.(rows))}} end

                        cond do
                          is_nil(share_pct) -> refuse.("assigned_share_pct is not set on the deal")
                          no_pos != [] -> refuse.("Loans without a POS value (check the Money unit, S3): #{Enum.join(no_pos, ", ")}")
                          missing != [] and mode in ["Apply shortlist", "Apply final", "Assign"] -> refuse.("Loan keys not found: #{Enum.join(missing, ", ")}")
                          mode in ["Preview shortlist", "Preview final"] ->
                            target_hold = if mode == "Preview shortlist", do: "Shortlisted", else: "Selected"
                            holding = for l <- loans, l.status == target_hold, do: l.orig_id
                            exceptions =
                              if get_in(wi, ["exceptions", "files"]) in [nil, []] do
                                %{}
                              else
                                cfg = %{csv_path: ["exceptions", "files"], required_columns: ["loan_id", "decision", "reason"], application_template: "{}", payload_template: "{}"}
                                case Dash.MetaFlows.Extensions.CSVExtractor.inspect_csv(wi, cfg, %{run_id: ctx.run_id}) do
                                  {:ok, res} ->
                                    entries = res |> Map.get("rows", []) |> Enum.map(fn e -> {col.(e, "loan_id"), String.downcase(col.(e, "decision")), col.(e, "reason")} end)
                                    Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(res)
                                    known = Enum.map(loans, & &1.orig_id)
                                    problems =
                                      Enum.flat_map(entries, fn {id, decision, reason} ->
                                        cond do
                                          decision not in ["include", "exclude"] -> ["#{id}: decision must be include or exclude"]
                                          id not in known -> ["#{id}: no such loan in this deal"]
                                          reason == "" -> ["#{id}: a reason is required"]
                                          true -> []
                                        end
                                      end)
                                    dup = (entries |> Enum.map(&elem(&1, 0))) -- (entries |> Enum.map(&elem(&1, 0)) |> Enum.uniq())
                                    if problems != [] or dup != [] do
                                      {:invalid, problems ++ Enum.map(dup, &"#{&1}: listed more than once")}
                                    else
                                      Map.new(entries, fn {id, decision, reason} -> {id, {decision, reason}} end)
                                    end
                                  _ -> :error
                                end
                              end
                            cond do
                              holding != [] -> refuse.("Previews stop once Apply has run: #{Enum.join(holding, ", ")} already #{target_hold}")
                              exceptions == :error -> refuse.("Exceptions CSV could not be read")
                              match?({:invalid, _}, exceptions) -> refuse.("Exceptions CSV: #{Enum.join(elem(exceptions, 1), "; ")}")
                              true ->
                                stage_stub = if mode == "Preview shortlist", do: "shortlist", else: "final"
                                proposals =
                                  Enum.map(loans, fn l ->
                                    ex = Map.get(exceptions, l.orig_id)
                                    reason = case ex do {_, r} -> r; _ -> "" end
                                    {decision, auto_reason} =
                                      if mode == "Preview shortlist" do
                                        cond do
                                          match?({"exclude", _}, ex) -> {"Not selected", ""}
                                          match?({"include", _}, ex) -> {"Shortlisted", ""}
                                          l.status == "Eligible" -> {"Shortlisted", ""}
                                          true -> {"Not selected", ""}
                                        end
                                      else
                                        qs = open_queries.(l.rec)
                                        cond do
                                          l.status != "Shortlisted" -> {"Not selected", "not shortlisted"}
                                          match?({"exclude", _}, ex) -> {"Not selected", ""}
                                          qs == :unknown -> {"Not selected", "queries could not be read (F4e)"}
                                          qs > 0 -> {"Not selected", "open query"}
                                          map_size(Map.get(l.rec, :attachments) || %{}) < 1 -> {"Not selected", "no documents"}
                                          true -> {"Selected", ""}
                                        end
                                      end
                                    %{l: l, decision: decision, reason: if(reason != "", do: reason, else: auto_reason)}
                                  end)
                                dm_missing_reason = for p <- proposals, mode == "Preview shortlist", p.l.status == "Data missing", p.reason == "", do: p.l.orig_id
                                issues = for p <- proposals, p.decision in ["Shortlisted", "Selected"], issue = other_deal_issue.(seqs, orig, p.l.orig_id), do: issue
                                hard_included = for p <- proposals, mode == "Preview shortlist", p.decision == "Shortlisted", Map.get(p.l.udfd, "screening_result") == "REJECTED_HARD", do: p.l.orig_id
                                cond do
                                  hard_included != [] -> refuse.("REJECTED_HARD loans cannot be included (only REJECTED_SOFT and DATA_MISSING loans can): #{Enum.join(hard_included, ", ")}")
                                  dm_missing_reason != [] -> refuse.("Data missing loans need an include/exclude exception with a reason: #{Enum.join(dm_missing_reason, ", ")}")
                                  issues != [] -> refuse.("I2: #{Enum.join(issues, "; ")}")
                                  proposals == [] -> refuse.("The deal has no loans")
                                  true ->
                                    lines = proposals |> Enum.map(fn p -> "#{p.l.orig_id}|#{p.decision}|#{p.reason}|#{p.l.pos}" end) |> Enum.sort() |> Enum.join("\n")
                                    code = sha6.(lines)
                                    Enum.each(proposals, fn p ->
                                      merge_udfd.(Dash.Applications.get_application!(p.l.id), %{"proposed_mode" => mode, "proposed_decision" => p.decision, "proposed_reason" => p.reason, "proposed_code" => code}, %{})
                                    end)
                                    chosen = Enum.filter(proposals, &(&1.decision in ["Shortlisted", "Selected"]))
                                    count = length(chosen)
                                    pos_total = chosen |> Enum.map(& &1.l.pos) |> Enum.sum()
                                    merge_udfd.(Dash.Applications.get_application!(deal.id), %{"#{stage_stub}_preview_code" => code, "#{stage_stub}_preview_count" => count, "#{stage_stub}_preview_pos_paise" => pos_total}, %{})
                                    task_stage = "Pool Review"
                                    label = if mode == "Preview shortlist", do: "shortlist", else: "final pool"
                                    stub = if mode == "Preview shortlist", do: "shortlist_approval_#{code}", else: "final_approval_#{code}"
                                    task_note =
                                      ensure_task.(Dash.Applications.get_application!(deal.id), task_stage, stub,
                                        "Approve #{label}: #{count} loans, ₹#{rupee_text.(pos_total)}",
                                        "Review the proposed list in DB1 (filter: proposed code = #{code}) and approve.")
                                    case task_note do
                                      {:ok, note} -> done.([["Code", code], ["Loans proposed", count], ["POS (₹)", rupee_text.(pos_total)], ["Approval task", note]])
                                      {:error, why} -> refuse.(why)
                                    end
                                end
                            end

                          mode in ["Apply shortlist", "Apply final"] ->
                            shortlist? = mode == "Apply shortlist"
                            from_mode = if shortlist?, do: "Preview shortlist", else: "Preview final"
                            stub_key = if shortlist?, do: "shortlist", else: "final"
                            task_stage = "Pool Review"
                            proposed = Enum.filter(loans, fn l -> Map.get(l.udfd, "proposed_mode") == from_mode end)
                            lines = proposed |> Enum.map(fn l -> "#{l.orig_id}|#{Map.get(l.udfd, "proposed_decision")}|#{Map.get(l.udfd, "proposed_reason")}|#{l.pos}" end) |> Enum.sort() |> Enum.join("\n")
                            code = sha6.(lines)
                            task = task_of.(deal, task_stage, "#{if shortlist?, do: "shortlist", else: "final"}_approval_#{code}")
                            picked = Enum.filter(proposed, &(Map.get(&1.udfd, "proposed_decision") in ["Shortlisted", "Selected"]))
                            issues = for l <- picked, issue = other_deal_issue.(seqs, orig, l.orig_id), do: issue
                            recheck =
                              if shortlist? do
                                for l <- proposed, l.status not in ["Eligible", "Not eligible", "Data missing", "Shortlisted", "Not selected"] or (l.status == "Data missing" and Map.get(l.udfd, "proposed_reason") in [nil, ""]), do: l.orig_id
                              else
                                for l <- picked, open_queries.(l.rec) != 0 or map_size(Map.get(l.rec, :attachments) || %{}) < 1, do: l.orig_id
                              end
                            cond do
                              proposed == [] -> refuse.("No #{from_mode} proposal exists; run it first")
                              Map.get(udfd, "#{stub_key}_preview_code") != code -> refuse.("The proposal changed since the preview (code #{code} vs #{inspect(Map.get(udfd, "#{stub_key}_preview_code"))})")
                              not approved.(task) -> refuse.("Approval task #{stub_key}_approval_#{code} is missing, not checked, or checked by its own maker")
                              issues != [] -> refuse.("I2: #{Enum.join(issues, "; ")}")
                              recheck != [] -> refuse.("Loans no longer pass the gate (open query, no documents, or no exception reason): #{Enum.join(recheck, ", ")}")
                              true ->
                                share_bp = round(share_pct * 100)
                                outcomes =
                                  Enum.map(proposed, fn l ->
                                    decision = Map.get(l.udfd, "proposed_decision")
                                    if l.status == decision do
                                      :skipped
                                    else
                                      rec = Dash.Applications.get_application!(l.id)
                                      changes = %{"decision_batch" => code, "decision_reason" => Map.get(l.udfd, "proposed_reason") || ""}
                                      changes = if not shortlist? and decision == "Selected", do: Map.put(changes, "bank_share_paise", bank_share.(share_bp, l.pos)), else: changes
                                      case merge_udfd.(rec, changes, %{status: decision}) do
                                        {:ok, _} -> :applied
                                        _ -> :refused
                                      end
                                    end
                                  end)
                                counts = Enum.frequencies(outcomes)
                                if not shortlist? and Map.get(counts, :refused, 0) == 0 do
                                  selected = Enum.filter(proposed, &(Map.get(&1.udfd, "proposed_decision") == "Selected"))
                                  total_pos = selected |> Enum.map(& &1.pos) |> Enum.sum()
                                  total_share = selected |> Enum.map(fn l -> bank_share.(share_bp, l.pos) end) |> Enum.sum()
                                  merge_udfd.(Dash.Applications.get_application!(deal.id), %{"selected_count" => length(selected), "selected_pos_paise" => total_pos, "consideration_paise" => total_share, "retained_pct" => (10_000 - round(share_pct * 100)) / 100}, %{})
                                end
                                done.([["Code", code], ["Applied", Map.get(counts, :applied, 0)], ["Skipped (already set)", Map.get(counts, :skipped, 0)], ["Refused", Map.get(counts, :refused, 0)]])
                            end

                          mode in ["Assign", "Re-export"] ->
                            reexport? = mode == "Re-export"
                            consideration = num.(Map.get(udfd, "consideration_paise"))
                            version = num.(Map.get(udfd, "lms_export_version"))
                            pay_task = task_of.(deal, "Final Cut", "consideration_payment")
                            rows = case field.(deal, :disbursal_details) do l when is_list(l) -> l; _ -> [] end
                            rows = if rows == [], do: (Dash.Repo.preload(deal, :disbursal_details) |> field.(:disbursal_details) |> List.wrap()), else: rows
                            paid_paise = case rows do [r] -> money_paise.(field.(r, :disbursal_amount)); _ -> nil end
                            utr = case rows do [r] -> Map.get(udfd_of.(r), "UTR Number*"); _ -> nil end
                            agreement_rs = num.(Map.get(udfd, "agreement_amount_rs"))
                            agreement_paise = if is_nil(agreement_rs), do: nil, else: round(agreement_rs * 100)
                            near = fn a, b -> not is_nil(a) and not is_nil(b) and abs(a - b) <= 100 end
                            issues = for l <- loans, l.status == "Selected", issue = other_deal_issue.(seqs, orig, l.orig_id), do: issue
                            assign_loans = Enum.filter(loans, &(&1.status in ["Selected", "Assigned"]))
                            share_bp = if is_nil(share_pct), do: 0, else: round(share_pct * 100)
                            residual = if is_nil(paid_paise), do: 0, else: paid_paise - (assign_loans |> Enum.map(fn l -> bank_share.(share_bp, l.pos) end) |> Enum.sum())
                            selected_count = num.(Map.get(udfd, "selected_count"))
                            selected_pos = num.(Map.get(udfd, "selected_pos_paise"))
                            cond do
                              reexport? and is_nil(version) -> refuse.("No export exists yet; run Assign")
                              not reexport? and not is_nil(version) -> refuse.("An export already exists (version #{trunc(version)}); use Re-export")
                              is_nil(consideration) -> refuse.("consideration_paise is not set; run Apply final")
                              not reexport? and not approved.(pay_task) -> refuse.("Payment task is missing, not checked, or checked by its own maker")
                              is_nil(paid_paise) -> refuse.("Expected exactly one payment row with an amount")
                              not near.(paid_paise, round(consideration)) or not near.(agreement_paise, round(consideration)) -> refuse.("Payment or agreement amount differs from the consideration by more than 1 rupee")
                              utr in [nil, ""] -> refuse.("UTR Number* is missing")
                              issues != [] -> refuse.("I2: #{Enum.join(issues, "; ")}")
                              assign_loans == [] -> refuse.("No Selected or Assigned loans in this deal")
                              is_nil(selected_count) or is_nil(selected_pos) or length(assign_loans) != round(selected_count) or Enum.sum(Enum.map(assign_loans, & &1.pos)) != round(selected_pos) ->
                                refuse.("Selected loans differ from the Apply final totals (count #{length(assign_loans)}, POS #{Enum.sum(Enum.map(assign_loans, & &1.pos))})")
                              abs(residual) > 100 -> refuse.("Paid amount differs from the sum of bank shares by more than 1 rupee (residual #{residual} paise)")
                              true ->
                                biggest = assign_loans |> Enum.sort_by(fn l -> {-l.pos, l.orig_id} end) |> first.()
                                # Set Selected -> Assigned, writing each loan's consideration in the same update.
                                failures =
                                  if reexport? do
                                    []
                                  else
                                    assign_loans
                                    |> Enum.filter(&(&1.status == "Selected"))
                                    |> Enum.flat_map(fn l ->
                                      cons = bank_share.(share_bp, l.pos) + if(biggest != nil and biggest.id == l.id, do: residual, else: 0)
                                      case merge_udfd.(Dash.Applications.get_application!(l.id), %{"consideration_paise" => cons}, %{status: "Assigned"}) do
                                        {:ok, _} -> []
                                        _ -> [l.orig_id]
                                      end
                                    end)
                                  end
                                # Build from every Assigned loan in loan_keys, including loans assigned by an earlier interrupted run.
                                if failures != [] do
                                  refuse.("Could not set these loans to Assigned; run Assign again: #{Enum.join(failures, ", ")}")
                                else
                                fresh = for l <- assign_loans, do: Map.put(l, :rec, preload_export.(Dash.Applications.get_application!(l.id)))
                                new_version = if reexport?, do: trunc(version) + 1, else: 1
                                assigned_on = DateTime.utc_now() |> DateTime.add(19_800, :second) |> DateTime.to_date() |> Date.to_iso8601()
                                deal_fresh = Dash.Applications.get_application!(deal.id)
                                {name, content, nrows, pos_sum, cons_sum, _res} =
                                  build_export.(deal_fresh, fresh, share_pct, utr, assigned_on, new_version, paid_paise)
                                case attach_to_deal.(deal.id, name, content) do
                                  {:ok, _} ->
                                    sha = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
                                    recorded = merge_udfd.(Dash.Applications.get_application!(deal.id), %{"lms_export_rows" => nrows, "lms_export_pos_paise" => pos_sum, "lms_export_sha256" => sha, "lms_export_version" => new_version}, %{})
                                    if not match?({:ok, _}, recorded), do: raise("export attached but its version could not be recorded: #{inspect(recorded)}")
                                    done.([["File", name], ["Rows", nrows], ["POS (₹)", rupee_text.(pos_sum)], ["Consideration (₹)", rupee_text.(cons_sum)], ["Paid (₹)", rupee_text.(paid_paise)], ["SHA-256", sha]])

                                  other ->
                                    refuse.("Export file could not be attached: #{inspect(other)}")
                                end
                                end
                            end

                          true ->
                            refuse.("Unknown mode #{inspect(mode)}")
                        end
                      rescue
                        error -> refuse.("MF3 crashed: #{Exception.message(error)}")
                      after
                        # The lock is cleared even if the step crashes (plan s7.6 step 3).
                        merge_udfd.(Dash.Applications.get_application!(deal0.id), %{"mf_run_lock" => ""}, %{})
                      end
                  end
              end

            :none ->
              refuse.("Deal #{deal_code} not found in the DA Deal product")

            {:error, reason} ->
              refuse.(reason)
          end
        end
      ]

      [[main_step], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.Executors.DAG,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
