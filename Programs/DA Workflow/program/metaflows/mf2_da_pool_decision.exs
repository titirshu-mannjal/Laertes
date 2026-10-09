# MetaFlow "DA Pool Decision" (MF2): preview and apply the shortlist and the final pool, assign, re-export. One for the instance.
# Status: DRAFT, no runtime proof.
#
# Task creation: Dash.Applications.AssignmentManager.create_task_from_config(config, deal, stage, force_task_origin: :events)
#   with the 10-item config of ardent_ubl/events/deviations_handling_event.exs l.390-408 (S4b). The documented alternative
#   ensure_event_task_from_config/3 (MCP spec-event.json syntax.task_helper) is used only if S4b shows the first fails.
# Attachment to the Deal: reload with get_application!, merge `attachments`, Repo.update (B SBL/Sarvam cam_pdf_extraction_workflow.exs
#   l.1419-1490); content upload by Dash.Integrations.Utils.FileUtils.upload_content_attachment/3 (MCP file-handling.json, DOCUMENTED; S5).
# Writes: Dash.Repo.update(Ecto.Changeset.change(app, %{status: ..., udfd: merged})) (Sarvam l.7270-7276 pattern; S4a/S4d).
# Product ids are set from STATUS.md (verify per instance). Not built: the R7 holding-period check (Q3) and the one-third retention rule (Q15).
#
# PROVE (plan s4): S1 maker != checker enforcement (enforced here regardless), S3 Money unit and entity reads, S4a status write,
# S4b task helper, S4c Task get_by / maker_id / checker_id, S4e `Dash.Repo.preload(loan, :queries)` and its `status`, S5 file attach,
# the CSV `row_entry` shape for the exceptions file (UNVERIFIED, read through `col`).
# Originator validation is not part of this program: no originator review task is checked.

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
  [:form, "deal", "Deal", [
    ["deal_code", "Deal", ["options", deal_options]],
    ["mode", "Mode", ["options", ["Preview shortlist", "Apply shortlist", "Preview final", "Apply final", "Assign", "Re-export"]]]
  ]],
  [:form, "exceptions", "Exceptions", [["files", "Exceptions CSV", "files"]]]
]

# DA Program Map: credit analyst runs waive / to_dd style decisions at D-T5, buyer ops runs the freeze at D-T7.
roles = [["credit_analyst", ["view", "create"]], ["buyer_ops", ["view", "create", "retry", "cancel"]]]

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      deal_product_id = "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b"
      pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
      lock_ttl_minutes = 30

      list = fn title, rows -> ["list", [title, rows]] end
      udfd_of = fn rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{} end
      # Keeps a boolean false (Map.get(...) || ... would turn it into nil).
      field = fn rec, k ->
        case Map.fetch(rec, k) do
          {:ok, v} -> v
          :error -> Map.get(rec, Atom.to_string(k))
        end
      end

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
              %Decimal{} = amount -> Decimal.to_float(amount) / 100.0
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
      # Rs with Indian digit grouping, no paise (task names and run summaries).
      inr_text = fn paise ->
        n = round((paise || 0) / 100)
        digits = Integer.to_string(abs(n))
        {head, tail} = if String.length(digits) > 3, do: String.split_at(digits, -3), else: {"", digits}
        head = head |> String.reverse() |> String.replace(~r/(\d{2})(?=\d)/, "\\1,") |> String.reverse()
        "Rs " <> (if n < 0, do: "-", else: "") <> (if head == "", do: tail, else: head <> "," <> tail)
      end
      rupee_text = fn paise ->
        p = abs(paise)
        (if paise < 0, do: "-", else: "") <> "#{div(p, 100)}.#{p |> rem(100) |> Integer.to_string() |> String.pad_leading(2, "0")}"
      end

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
      # TEST ONLY (8 Oct 2026, user decision): one user holds da_task_manager as maker and checker. Set to false before the demo to restore four-eyes approval.
      allow_self_approval = true
      # The DD outcome is prefilled by the intake, so a loan enters the final pool only after the reviewer completed the DD task.
      dd_done = fn rec ->
        case Dash.Repo.get_by(Dash.Applications.Task, application_id: rec.id, stage_name: "Loan Review", stub: "dd_checklist") do
          nil -> false
          task -> to_string(Map.get(task, :maker_status)) == "done"
        end
      end
      approved = fn task -> not is_nil(task) and task.checked == true and not is_nil(task.checker_id) and (allow_self_approval or task.checker_id != task.maker_id) end

      csv_escape = fn v ->
        s = if is_nil(v), do: "", else: to_string(v)
        # A text cell that starts with = + - @ would run as a formula in Excel; a leading apostrophe stops that.
        s = if Regex.match?(~r/^[=+\-@]/, s), do: "'" <> s, else: s
        if String.contains?(s, [",", "\"", "\n", "\r"]), do: "\"" <> String.replace(s, "\"", "\"\"") <> "\"", else: s
      end

      short_code = fn text -> :crypto.hash(:sha256, text) |> Base.encode16(case: :lower) |> binary_part(0, 10) end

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

      # Create the approval task unless the same stub already exists (identical re-preview creates none).
      ensure_task = fn deal, stage, stub, name, desc ->
        case task_of.(deal, stage, stub) do
          nil ->
            config = [
              9999, stub, name, desc, "assessment",
              ["maker:role:da_task_manager", "checker:role:da_task_manager"],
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

      # pos in paise: the loan's pos_paise written by MF1 from the tape (the Loan Screening BRE reads the same value), else disbursal_details[0].principal_outstanding.
      pos_paise_of = fn loan ->
        from_entity =
          case field.(loan, :disbursal_details) do
            l when is_list(l) -> case first.(l) do nil -> nil; d -> money_paise.(field.(d, :principal_outstanding)) end
            _ -> nil
          end
        (case num.(Map.get(udfd_of.(loan), "pos_paise")) do nil -> nil; n -> round(n) end) || from_entity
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

      # Other deals of this originator (same branch, not cancelled, not this one). The loan key is "<deal code>-<loan id>", so no deal numbering is needed.
      # The originator's loans share its branch, so the list is large; if it reaches the page limit the check would be blind, so the run refuses.
      other_deals = fn orig, this_id ->
        case Dash.Applications.list_applications(%{filters: [%{field: :branch_name, op: :==, value: orig}], page_size: 1000}) do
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

      # Each loan's bank share was fixed at Apply final and stored on the loan; use it, not a recomputation from today's terms.
      stored_share = fn l, share_bp ->
        case num.(Map.get(l.udfd, "bank_share_paise")) do
          nil -> bank_share.(share_bp, l.pos)
          n -> round(n)
        end
      end

      other_deal_issue = fn deals, loan_id ->
        # I2 re-check: not Shortlisted, Selected or Assigned in any other live deal of this originator.
        Enum.find_value(deals, fn other ->
          case lookup.("#{other}-#{loan_id}", pool_product_id) do
            {:ok, l} -> if status_of.(l) in ["Shortlisted", "Selected", "Assigned"], do: "loan #{loan_id} is already #{status_of.(l)} in deal #{other}", else: nil
            {:error, r} -> "#{loan_id}: #{r}"
            :none -> nil
          end
        end)
      end

      build_export = fn deal, loans, share_pct, utr, assigned_on, version, paid ->
        udfd = udfd_of.(deal)
        # Each Assigned loan's consideration = bank share + residual on the largest-POS loan (tie: lowest orig_loan_id).
        share_bp = round(share_pct * 100)
        shares = Enum.map(loans, fn l -> {l, stored_share.(l, share_bp)} end)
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
            disb_cell =
              case dd && field.(dd, :disbursal_date) do
                %Date{} = d -> Date.to_iso8601(d)
                %DateTime{} = d -> d |> DateTime.to_date() |> Date.to_iso8601()
                %NaiveDateTime{} = d -> d |> NaiveDateTime.to_date() |> Date.to_iso8601()
                v when is_binary(v) -> v
                _ -> ""
              end
            collateral_cell = if pi, do: money_cell.(field.(pi, :final_collateral_value)), else: ""
            [
              field.(deal, :lender_unique_id), to_string(field.(deal, :branch_name)), Map.get(udfd, "cut_off_date"), assigned_on,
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
        name = "lms_export_#{field.(deal, :lender_unique_id)}_v#{version}.csv"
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
              stage = stage_of.(deal0)
              policy_task = task_of.(deal0, "Pool Intake", "deal_terms_limits")
              required_stage =
                case mode do
                  m when m in ["Preview shortlist", "Apply shortlist"] -> ["Pool Review"]
                  m when m in ["Preview final", "Apply final"] -> ["Pool Review"]
                  "Assign" -> ["Final Cut"]
                  "Re-export" -> ["Final Cut"]
                  _ -> []
                end

              cond do
                not approved.(policy_task) -> refuse.("The deal terms task is missing, not approved, or was approved by the person who prepared it.")
                stage not in required_stage -> refuse.("#{mode} can only run while the deal is in #{Enum.join(required_stage, " or ")}; it is in #{inspect(stage)}.")
                true ->
                  case take_lock.(deal0, ctx.run_id) do
                    {:error, reason} -> refuse.(reason)
                    {:ok, deal} ->
                      try do
                        udfd = udfd_of.(deal)
                        others = other_deals.(orig, deal.id)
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
                        no_pos = for l <- loans, is_nil(l.pos), l.status in ["Eligible", "Shortlisted", "Selected", "Assigned"], do: l.orig_id
                        loans = Enum.map(loans, fn l -> if is_nil(l.pos), do: %{l | pos: 0}, else: l end)
                        report = fn rows -> rows ++ (if missing == [], do: [], else: [["Loans not found", Enum.join(missing, ", ")]]) ++ (if no_pos == [], do: [], else: [["Loans without POS", Enum.join(no_pos, ", ")]]) end
                        done = fn rows -> {:completed, %{"ok" => true, "render_component" => list.("Pool decision: #{mode}", report.(rows))}} end

                        cond do
                          others == :too_many -> refuse.("This originator has too many applications to check for double sales. Ask an administrator.")
                          others == :error -> refuse.("Could not list the originator's other deals. Try again.")
                          is_nil(share_pct) or share_pct <= 0 or share_pct > 100 or share_pct != Float.round(share_pct, 2) -> refuse.("The bank share on the deal must be above 0 and at most 100, with at most two decimals.")
                          no_pos != [] -> refuse.("These loans have no principal outstanding value: #{Enum.join(no_pos, ", ")}")
                          missing != [] and mode in ["Apply shortlist", "Apply final", "Assign"] -> refuse.("These loans were not found in the Pool Loan product: #{Enum.join(missing, ", ")}")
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
                              holding != [] -> refuse.("These loans are already #{target_hold}, so the proposal can no longer be changed: #{Enum.join(holding, ", ")}")
                              exceptions == :error -> refuse.("The exceptions file could not be read")
                              match?({:invalid, _}, exceptions) -> refuse.("The exceptions file has problems: #{Enum.join(elem(exceptions, 1), "; ")}")
                              true ->
                                stage_stub = if mode == "Preview shortlist", do: "shortlist", else: "final"
                                # ---- Shortlist selection (9 Oct 2026): saved criteria on the Deal + per-loan overrides + the exceptions CSV.
                                # Phase 1 decides each loan's eligibility with a reason; phase 2 ranks the candidates (forced includes first)
                                # and fills the pool up to the target within the state and district caps. Every loan left out has one reason.
                                sl_decisions =
                                  if mode != "Preview shortlist" do
                                    %{}
                                  else
                                    crit = fn k -> num.(Map.get(udfd, k)) end
                                    target_paise = case crit.("sel_target_pool_rs") do v when is_number(v) and v > 0 -> round(v * 100); _ -> nil end
                                    state_cap = crit.("sel_max_state_pct")
                                    district_cap = crit.("sel_max_district_pct")
                                    min_bureau = crit.("sel_min_bureau_score")
                                    max_ltv = crit.("sel_max_ltv_pct")
                                    order = to_string(Map.get(udfd, "sel_order") || "Lowest current DPD")
                                    txt = fn u, k -> to_string(Map.get(u, k) || "") end
                                    override_of = fn l ->
                                      case Map.get(exceptions, l.orig_id) do
                                        {d, r} -> {d, r}
                                        _ ->
                                          case txt.(l.udfd, "pool_override") do
                                            "Include" -> {"include", txt.(l.udfd, "pool_override_reason")}
                                            "Exclude" -> {"exclude", txt.(l.udfd, "pool_override_reason")}
                                            _ -> nil
                                          end
                                      end
                                    end
                                    phase1 =
                                      Enum.map(loans, fn l ->
                                        u = l.udfd
                                        ov = override_of.(l)
                                        sr = txt.(u, "screening_result")
                                        bureau = num.(Map.get(u, "bureau_score"))
                                        ltv = num.(Map.get(u, "ltv_at_sanction_pct"))
                                        cond do
                                          match?({"exclude", _}, ov) -> {l, :out, "excluded by reviewer: " <> elem(ov, 1)}
                                          match?({"include", _}, ov) -> {l, :forced, "included by reviewer: " <> elem(ov, 1)}
                                          sr == "REJECTED_HARD" -> {l, :out, "blocking term: " <> txt.(u, "failed_rules")}
                                          sr == "REJECTED_SOFT" -> {l, :out, "waivable term: " <> txt.(u, "failed_rules") <> " (include with a reason to shortlist)"}
                                          sr == "DATA_MISSING" or l.status == "Data missing" -> {l, :out, "data missing"}
                                          l.status != "Eligible" -> {l, :out, "status " <> to_string(l.status)}
                                          is_number(min_bureau) and is_number(bureau) and bureau < min_bureau -> {l, :out, "bureau score below #{round(min_bureau)}"}
                                          is_number(max_ltv) and is_number(ltv) and ltv > max_ltv -> {l, :out, "LTV above #{max_ltv}%"}
                                          true -> {l, :candidate, ""}
                                        end
                                      end)
                                    sort_key = fn l ->
                                      u = l.udfd
                                      case order do
                                        "Highest seasoning" -> -(num.(Map.get(u, "mob_months")) || 0)
                                        "Lowest LTV" -> num.(Map.get(u, "ltv_at_sanction_pct")) || 999
                                        "Highest principal outstanding" -> -(l.pos || 0)
                                        _ -> num.(Map.get(u, "current_dpd")) || 0
                                      end
                                    end
                                    forced = for {l, :forced, r} <- phase1, do: {l, r, true}
                                    cands = (for {l, :candidate, _} <- phase1, do: l) |> Enum.sort_by(fn l -> {sort_key.(l), l.orig_id} end) |> Enum.map(fn l -> {l, "", false} end)
                                    base = target_paise || Enum.sum(Enum.map(forced ++ cands, fn {l, _, _} -> l.pos || 0 end))
                                    base = max(base, 1)
                                    {placed, _} =
                                      Enum.map_reduce(forced ++ cands, %{total: 0, state: %{}, district: %{}}, fn {l, r, forced?}, acc ->
                                        st = txt.(l.udfd, "state")
                                        di = txt.(l.udfd, "district")
                                        pos = l.pos || 0
                                        st_share = (Map.get(acc.state, st, 0) + pos) * 100 / base
                                        di_share = (Map.get(acc.district, di, 0) + pos) * 100 / base
                                        cond do
                                          not forced? and is_integer(target_paise) and acc.total + pos > target_paise -> {{l, "Not selected", "over the target pool size"}, acc}
                                          not forced? and is_number(state_cap) and st != "" and st_share > state_cap -> {{l, "Not selected", "state cap #{state_cap}% reached (#{st})"}, acc}
                                          not forced? and is_number(district_cap) and di != "" and di_share > district_cap -> {{l, "Not selected", "district cap #{district_cap}% reached (#{di})"}, acc}
                                          true ->
                                            {{l, "Shortlisted", r},
                                             %{acc | total: acc.total + pos, state: Map.update(acc.state, st, pos, &(&1 + pos)), district: Map.update(acc.district, di, pos, &(&1 + pos))}}
                                        end
                                      end)
                                    Map.merge(Map.new(for {l, :out, r} <- phase1, do: {l.orig_id, {"Not selected", r}}), Map.new(placed, fn {l, d, r} -> {l.orig_id, {d, r}} end))
                                  end
                                proposals =
                                  Enum.map(loans, fn l ->
                                    ex = Map.get(exceptions, l.orig_id)
                                    reason = if mode == "Preview shortlist", do: "", else: (case ex do {_, r} -> r; _ -> "" end)
                                    {decision, auto_reason} =
                                      if mode == "Preview shortlist" do
                                        Map.get(sl_decisions, l.orig_id, {"Not selected", "no decision"})
                                      else
                                        qs = open_queries.(l.rec)
                                        cond do
                                          l.status != "Shortlisted" -> {"Not selected", "not shortlisted"}
                                          match?({"exclude", _}, ex) -> {"Not selected", ""}
                                          Map.get(l.udfd, "dd_outcome") == "Fail" -> {"Not selected", "due diligence failed"}
                                          Map.get(l.udfd, "dd_outcome") != "Pass" -> {"Not selected", "due diligence not recorded"}
                                          not dd_done.(l.rec) -> {"Not selected", "due-diligence task not completed by the reviewer"}
                                          qs == :unknown -> {"Not selected", "open queries could not be read"}
                                          qs > 0 -> {"Not selected", "open query"}
                                          map_size(Map.get(l.rec, :attachments) || %{}) < 1 -> {"Not selected", "no documents"}
                                          true -> {"Selected", ""}
                                        end
                                      end
                                    %{l: l, decision: decision, reason: if(reason != "", do: reason, else: auto_reason)}
                                  end)
                                dm_missing_reason = for p <- proposals, mode == "Preview shortlist", p.decision == "Shortlisted", p.l.status == "Data missing", p.reason in ["", "included by reviewer: "], do: p.l.orig_id
                                issues = for p <- proposals, p.decision in ["Shortlisted", "Selected"], issue = other_deal_issue.(others, p.l.orig_id), do: issue
                                hard_included = for p <- proposals, mode == "Preview shortlist", p.decision == "Shortlisted", Map.get(p.l.udfd, "screening_result") == "REJECTED_HARD", do: p.l.orig_id
                                cond do
                                  hard_included != [] -> refuse.("Loans rejected on a hard rule cannot be included; only soft-rejected and data-missing loans can: #{Enum.join(hard_included, ", ")}")
                                  dm_missing_reason != [] -> refuse.("Loans with missing data need an include or exclude line with a reason in the exceptions file: #{Enum.join(dm_missing_reason, ", ")}")
                                  issues != [] -> refuse.("Already committed in another deal: #{Enum.join(issues, "; ")}")
                                  proposals == [] -> refuse.("The deal has no loans")
                                  true ->
                                    lines = proposals |> Enum.map(fn p -> "#{p.l.orig_id}|#{p.decision}|#{p.reason}|#{p.l.pos}" end) |> Enum.sort() |> Enum.join("\n")
                                    code = short_code.(lines)
                                    Enum.each(proposals, fn p ->
                                      merge_udfd.(Dash.Applications.get_application!(p.l.id), %{"proposed_mode" => mode, "proposed_decision" => p.decision, "proposed_reason" => p.reason, "proposed_code" => code}, %{})
                                    end)
                                    chosen = Enum.filter(proposals, &(&1.decision in ["Shortlisted", "Selected"]))
                                    count = length(chosen)
                                    pos_total = chosen |> Enum.map(& &1.l.pos) |> Enum.sum()
                                    merge_udfd.(Dash.Applications.get_application!(deal.id), %{"#{stage_stub}_preview_code" => code, "#{stage_stub}_preview_count" => count, "#{stage_stub}_preview_pos_paise" => pos_total}, %{})
                                    # The full proposal as a CSV on the Deal: edit decision/reason and upload it as the exceptions file to override in bulk.
                                    csv_rows =
                                      proposals
                                      |> Enum.sort_by(& &1.l.orig_id)
                                      |> Enum.map(fn p ->
                                        u = p.l.udfd
                                        [p.l.orig_id, (if p.decision in ["Shortlisted", "Selected"], do: "include", else: "exclude"), (if p.reason == "", do: "proposal", else: p.reason),
                                         to_string(Map.get(u, "screening_result") || ""), to_string(Map.get(u, "failed_rules") || ""), rupee_text.(p.l.pos || 0),
                                         to_string(Map.get(u, "state") || ""), to_string(Map.get(u, "district") || ""), to_string(Map.get(u, "refresh_movement") || "")]
                                      end)
                                    csv_content =
                                      ([["loan_id", "decision", "reason", "screening_result", "failed_rules", "principal_outstanding_rs", "state", "district", "since_refresh"]] ++ csv_rows)
                                      |> Enum.map(fn r -> r |> Enum.map(csv_escape) |> Enum.join(",") end) |> Enum.join("\r\n")
                                    try do attach_to_deal.(deal.id, "#{Map.get(udfd, "deal_code") || deal.lender_unique_id}_#{stage_stub}_proposal_#{code}.csv", csv_content) rescue _ -> :ok end
                                    task_stage = "Pool Review"
                                    label = if mode == "Preview shortlist", do: "shortlist", else: "final pool"
                                    stub = if mode == "Preview shortlist", do: "shortlist_approval_#{code}", else: "final_approval_#{code}"
                                    task_note =
                                      ensure_task.(Dash.Applications.get_application!(deal.id), task_stage, stub,
                                        "Approve #{label}: #{count} loans, #{inr_text.(pos_total)}",
                                        "On this deal open 'Shortlist and final pool' and check buttons 4 (loans in) and 5 (loans out) for proposal #{code}; every loan shows why it is in or out. The full list is also in the deal's Documents as a CSV. Approve this task if the list is right; then run 'DA Pool Decision' with mode 'Apply #{label}'.")
                                    case task_note do
                                      {:ok, _note} -> done.([["Proposal", code], ["Loans proposed", count], ["Principal outstanding", inr_text.(pos_total)], ["Next", "Review buttons 4 and 5 on 'Shortlist and final pool', then approve the task 'Approve #{label}'"]])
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
                            code = short_code.(lines)
                            task = task_of.(deal, task_stage, "#{if shortlist?, do: "shortlist", else: "final"}_approval_#{code}")
                            picked = Enum.filter(proposed, &(Map.get(&1.udfd, "proposed_decision") in ["Shortlisted", "Selected"]))
                            issues = for l <- picked, issue = other_deal_issue.(others, l.orig_id), do: issue
                            recheck =
                              if shortlist? do
                                for l <- proposed, l.status not in ["Eligible", "Not eligible", "Data missing", "Shortlisted", "Not selected"] or (l.status == "Data missing" and Map.get(l.udfd, "proposed_reason") in [nil, ""]), do: l.orig_id
                              else
                                for l <- picked, open_queries.(l.rec) != 0 or map_size(Map.get(l.rec, :attachments) || %{}) < 1 or Map.get(l.udfd, "dd_outcome") != "Pass" or not dd_done.(l.rec), do: l.orig_id
                              end
                            cond do
                              proposed == [] -> refuse.("There is no proposal yet. Run #{from_mode} first.")
                              Map.get(udfd, "#{stub_key}_preview_code") != code -> refuse.("The proposal changed since the preview. Run the preview again and get the new proposal approved.")
                              not approved.(task) -> refuse.("The approval task for this proposal is missing, not approved, or was approved by the person who prepared it.")
                              issues != [] -> refuse.("Already committed in another deal: #{Enum.join(issues, "; ")}")
                              recheck != [] -> refuse.("These loans no longer pass (open query, no documents, due diligence not passed, or no reason recorded): #{Enum.join(recheck, ", ")}")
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
                                if shortlist? and Map.get(counts, :refused, 0) == 0 do
                                  merge_udfd.(Dash.Applications.get_application!(deal.id), %{"shortlisted_count" => length(picked), "shortlisted_pos_paise" => picked |> Enum.map(& &1.pos) |> Enum.sum()}, %{})
                                end
                                if Map.get(counts, :refused, 0) > 0 do
                                  refuse.("#{Map.get(counts, :refused, 0)} loan(s) could not be updated; #{Map.get(counts, :applied, 0)} were applied. Run the same Apply again to finish.")
                                else
                                  done.([["Code", code], ["Applied", Map.get(counts, :applied, 0)], ["Skipped (already set)", Map.get(counts, :skipped, 0)]])
                                end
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
                            issues = for l <- loans, l.status == "Selected", issue = other_deal_issue.(others, l.orig_id), do: issue
                            assign_loans = Enum.filter(loans, &(&1.status in ["Selected", "Assigned"]))
                            share_bp = if is_nil(share_pct), do: 0, else: round(share_pct * 100)
                            residual = if is_nil(paid_paise), do: 0, else: paid_paise - (assign_loans |> Enum.map(fn l -> stored_share.(l, share_bp) end) |> Enum.sum())
                            mismatch = for l <- assign_loans, stored = num.(Map.get(l.udfd, "bank_share_paise")), round(stored) != bank_share.(share_bp, l.pos), do: l.orig_id
                            selected_count = num.(Map.get(udfd, "selected_count"))
                            selected_pos = num.(Map.get(udfd, "selected_pos_paise"))
                            cond do
                              reexport? and is_nil(version) -> refuse.("There is no export yet. Run Assign first.")
                              not reexport? and not is_nil(version) -> refuse.("An export already exists (version #{trunc(version)}). Use Re-export to rebuild it.")
                              is_nil(consideration) -> refuse.("The final pool has not been applied yet. Run Apply final first.")
                              not reexport? and not approved.(pay_task) -> refuse.("The payment task is missing, not approved, or was approved by the person who prepared it.")
                              is_nil(paid_paise) -> refuse.("Record exactly one payment, with an amount, in the payment task.")
                              not near.(paid_paise, round(consideration)) or not near.(agreement_paise, round(consideration)) -> refuse.("The payment or the agreement amount differs from the consideration by more than Rs 1.")
                              utr in [nil, ""] -> refuse.("The payment has no UTR.")
                              issues != [] -> refuse.("Already committed in another deal: #{Enum.join(issues, "; ")}")
                              assign_loans == [] -> refuse.("There are no Selected or Assigned loans in this deal.")
                              mismatch != [] -> refuse.("The bank share changed after the final pool was applied (loans: #{Enum.join(mismatch, ", ")}). Restore the deal terms, or apply the final pool again.")
                              is_nil(selected_count) or is_nil(selected_pos) or length(assign_loans) != round(selected_count) or Enum.sum(Enum.map(assign_loans, & &1.pos)) != round(selected_pos) ->
                                refuse.("The selected loans do not match the totals recorded when the final pool was applied.")
                              abs(residual) > 100 -> refuse.("The amount paid differs from the sum of the loans' bank shares by more than Rs 1.")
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
                                      cons = stored_share.(l, share_bp) + if(biggest != nil and biggest.id == l.id, do: residual, else: 0)
                                      case merge_udfd.(Dash.Applications.get_application!(l.id), %{"consideration_paise" => cons}, %{status: "Assigned"}) do
                                        {:ok, _} -> []
                                        _ -> [l.orig_id]
                                      end
                                    end)
                                  end
                                # Build from every Assigned loan in loan_keys, including loans assigned by an earlier interrupted run.
                                if failures != [] do
                                  refuse.("These loans could not be set to Assigned. Run Assign again: #{Enum.join(failures, ", ")}")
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
                                    done.([["File", name], ["Loans", nrows], ["Principal outstanding, Rs", rupee_text.(pos_sum)], ["Consideration, Rs", rupee_text.(cons_sum)], ["Paid, Rs", rupee_text.(paid_paise)], ["SHA-256", sha]])

                                  other ->
                                    refuse.("The export file could not be saved on the deal. Run Assign again.")
                                end
                                end
                            end

                          true ->
                            refuse.("Unknown mode.")
                        end
                      rescue
                        error -> refuse.("The run stopped unexpectedly: #{Exception.message(error)}")
                      after
                        # The lock is cleared even if the step crashes (plan s7.6 step 3).
                        merge_udfd.(Dash.Applications.get_application!(deal0.id), %{"mf_run_lock" => ""}, %{})
                      end
                  end
              end

            :none ->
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

            {:error, reason} ->
              refuse.(reason)
          end
        end
      ]

      [[main_step], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
