# MF2 DA Document Intake - <ORIG>   (one copy per originator; DA-Build-Plan.md s7.5). Status: DRAFT, no runtime proof.
#
# Base: meta-flows/ardent_crm_import_workflow.updated.exs (ZipPackage.inspect l.12-16, MaterializedFileUploader.upload l.1566-1570 and
# l.1786-1789, workspace cleanup l.1982-2000) and B SBL/Sarvam Workflow/cam_pdf_extraction_workflow.exs l.1419-1490
# (reload the application, merge `attachments`, Repo.update; key conflicts are errors).
# Folder layout follows DA_Demo_Sample_Cases_20: <wrapper>/CASE_nn_LNxxxxx_<tag>/<CATEGORY>/<file>, plus 00_POOL_FILES and 00_README.pdf
# (ignored). A loan folder is matched by the tape column `case_folder` (udfd), else by loan id. The attachment name is <CATEGORY>__<file>.
# Not used: Dash.Extractor.Attachments.register/2 (runs inside the GPT-extraction state) and the step attachment delta.
#
# Deployment: product ids are set from STATUS.md (verify per instance). Placeholder replaced once per originator: __ORIG__.
# PROVE (plan s4/P-04): that the uploader stores the input "name" as `client_name` (the repeat-skip check below depends on it),
# the `client_size` key, 200 MB ZIP acceptance, and `get_current_stage` on a listed application.
# Originator validation is not part of this program: no originator review task is checked.

inputs = [
  [:form, "deal", "Deal", [["deal_code", "Deal code", "string"]]],
  [:form, "docs", "Documents", [["files", "Loan documents ZIP", "files"]]]
]

roles = [["orig_uploader", ["view", "create"]], ["buyer_ops", ["view", "create", "retry"]]]

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      orig = "__ORIG__"
      deal_product_id = "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b"
      pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
      lock_ttl_minutes = 30

      list = fn title, rows -> ["list", [title, rows]] end
      pad3 = fn n -> n |> Integer.to_string() |> String.pad_leading(3, "0") end
      udfd_of = fn rec -> Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{} end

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

      merge_udfd = fn rec, changes ->
        Dash.Repo.update(Ecto.Changeset.change(rec, %{udfd: Map.merge(udfd_of.(rec), changes)}))
      end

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
          case merge_udfd.(deal, %{"mf_run_lock" => "#{run_id}|#{DateTime.to_iso8601(now)}"}) do
            {:ok, d} -> {:ok, d}
            other -> {:error, "lock write failed: #{inspect(other)}"}
          end
        end
      end

      # Workspace cleanup as Ardent l.1982-2000.
      cleanup = fn
        %{"workspace" => workspace} when is_binary(workspace) ->
          root = Path.expand(Path.join(System.tmp_dir!(), "dash_zip_package"))
          expanded = Path.expand(workspace)
          if String.starts_with?(expanded <> "/", root <> "/"), do: File.rm_rf(expanded)
          :ok
        _ -> :ok
      end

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
            stage = Dash.Applications.get_current_stage(deal)
            policy_task = Dash.Repo.get_by(Dash.Applications.Task, application_id: deal.id, stage_name: "Originator Evaluation", stub: "originator_evaluation")
            previous = if seq > 1, do: lookup.("DA-#{orig}-#{pad3.(seq - 1)}", deal_product_id), else: {:ok, :first}

            cond do
              to_string(deal.branch_name) != orig -> refuse.("Deal branch_name is not this originator")
              stage not in ["Pool Review"] -> refuse.("Deal is in stage #{inspect(stage)}; expected Pool Review")
              is_nil(policy_task) or policy_task.checked != true -> refuse.("Originator Evaluation task (D-T3) is missing or not approved")
              Map.get(udfd_of.(deal), "deal_code") != deal.lender_unique_id -> refuse.("deal_code UDF differs from the deal's lender_unique_id")
              match?({:error, _}, previous) or previous == :none -> refuse.("Previous deal DA-#{orig}-#{pad3.(seq - 1)} does not exist (no gaps allowed)")
              true ->
                case take_lock.(deal, ctx.run_id) do
                  {:error, reason} -> refuse.(reason)
                  {:ok, locked} ->
                    {:ok, %{"ok" => true, "deal_id" => to_string(locked.id), "deal_code" => deal_code, "seq" => seq,
                            "render_component" => list.("Deal check", [["Deal", deal_code], ["Stage", stage]])}}
                end
            end
          else
            {:seq, false} -> refuse.("deal_code must look like #{prefix}001")
            {:deal, {:error, reason}} -> refuse.(reason)
            {:deal, :none} -> refuse.("Deal #{deal_code} not found in this originator's DA Deal product")
          end
        end
      ]

      intake_step = [
        "intake",
        "Attach Loan Documents",
        [["load_deal"], fn _wi, sr, _ctx -> get_in(sr, ["load_deal", "ok"]) == true end],
        fn wi, step_results, _message, ctx ->
          deal = Map.get(step_results, "load_deal", %{})
          seq = Map.get(deal, "seq")
          deal_id = Map.get(deal, "deal_id")

          try do
            case Dash.MetaFlows.Extensions.ZipPackage.inspect(wi, run_id: ctx.run_id, zip_path: ["docs", "files"], extract_dir: "da-doc-intake") do
              {:ok, %{"files" => files} = package} ->
                # Loan lookup tables from the deal's loan_keys: case folder (tape column case_folder) and loan id.
                deal_rec = Dash.Applications.get_application!(deal_id)
                keys = deal_rec |> udfd_of.() |> Map.get("loan_keys") |> to_string() |> String.split("\n", trim: true) |> Enum.map(&String.trim/1)
                loans = for k <- keys, {:ok, loan} <- [lookup.(k, pool_product_id)], do: loan
                by_name =
                  Enum.reduce(loans, %{}, fn loan, acc ->
                    u = udfd_of.(loan)
                    acc
                    |> Map.put(to_string(Map.get(u, "orig_loan_id") || ""), loan)
                    |> Map.put(to_string(Map.get(u, "case_folder") || ""), loan)
                  end)
                  |> Map.delete("")

                visible =
                  Enum.reject(files, fn f ->
                    parts = Path.split(f["filename"])
                    "__MACOSX" in parts or String.starts_with?(Path.basename(f["filename"]), ".")
                  end)

                # The ZIP may carry one wrapper folder above the loan folders (the sample pack does). Use the first depth at which
                # a path segment names a known loan.
                segs = fn f -> Path.split(f["filename"]) end
                depth =
                  Enum.find([0, 1], 0, fn d ->
                    Enum.any?(visible, fn f ->
                      parts = segs.(f)
                      length(parts) > d + 1 and Map.has_key?(by_name, Enum.at(parts, d))
                    end)
                  end)

                # {folder, category, file}. Category = the subfolder under the loan folder; a file directly in the loan folder is CASE.
                placed =
                  Enum.flat_map(visible, fn f ->
                    parts = segs.(f)
                    if length(parts) > depth + 1 do
                      folder = Enum.at(parts, depth)
                      rest = Enum.drop(parts, depth + 1)
                      category = if length(rest) > 1, do: hd(rest), else: "CASE"
                      [{folder, category, f}]
                    else
                      []
                    end
                  end)

                {pool_files, loan_files} = Enum.split_with(placed, fn {folder, _, _} -> String.starts_with?(folder, "00_") end)
                by_folder = Enum.group_by(loan_files, fn {folder, _, _} -> folder end)

                outcomes =
                  Enum.map(by_folder, fn {folder, entries} ->
                    case Map.get(by_name, folder) do
                      nil ->
                        %{"folder" => folder, "result" => "unmatched", "detail" => "no loan in this deal has case_folder or loan id #{folder}", "files" => length(entries), "errors" => []}

                      loan ->
                        status = Map.get(loan, :status) || Map.get(loan, "status")

                        if status != "Shortlisted" do
                          %{"folder" => folder, "result" => "unmatched", "detail" => "loan status is #{inspect(status)}, not Shortlisted", "files" => length(entries), "errors" => []}
                        else
                          loan = Dash.Applications.get_application!(loan.id)
                          raw_existing = Map.get(loan, :attachments)
                          existing = if is_map(raw_existing), do: raw_existing, else: %{}

                          {new_files, skipped, errors} =
                            Enum.reduce(entries, {%{}, 0, []}, fn {_folder, category, file}, {acc, skipped, errs} ->
                              base = Path.basename(file["filename"])
                              name = "#{category}__#{base}"
                              size =
                                case File.stat(file["path"]) do
                                  {:ok, %{size: s}} -> to_string(s)
                                  _ -> nil
                                end
                              same = fn {_k, desc} ->
                                is_map(desc) and Map.get(desc, "client_name") == name and not is_nil(size) and to_string(Map.get(desc, "client_size")) == size
                              end
                              already = Enum.any?(existing, same) or Enum.any?(acc, same)

                              if already do
                                {acc, skipped + 1, errs}
                              else
                                case Dash.MetaFlows.MaterializedFileUploader.upload(%{"path" => file["path"], "name" => name}) do
                                  {:ok, a} -> {Map.put(acc, a["s3_path"], a), skipped, errs}
                                  other -> {acc, skipped, errs ++ ["#{base}: #{inspect(other)}"]}
                                end
                              end
                            end)

                          # Merge into the loan's attachments; a key held with a different descriptor is an error (Sarvam l.1419-1490).
                          merge_errors =
                            cond do
                              not is_nil(raw_existing) and not is_map(raw_existing) -> ["attachments field is not a map"]
                              map_size(new_files) == 0 -> []
                              Enum.any?(new_files, fn {k, d} -> Map.has_key?(existing, k) and Map.get(existing, k) != d end) -> ["attachment key conflict"]
                              true ->
                                case Dash.Repo.update(Ecto.Changeset.change(loan, %{attachments: Map.merge(existing, new_files)})) do
                                  {:ok, _} -> []
                                  other -> ["attachment update failed: #{inspect(other)}"]
                                end
                            end

                          %{"folder" => folder, "result" => "matched", "detail" => "", "files" => length(entries), "attached" => map_size(new_files), "skipped" => skipped, "errors" => errors ++ merge_errors}
                        end
                    end
                  end)

                matched = Enum.filter(outcomes, &(&1["result"] == "matched"))
                unmatched = Enum.filter(outcomes, &(&1["result"] == "unmatched"))
                errored = Enum.filter(outcomes, &(&1["errors"] != []))
                summary = %{
                  "folders_matched" => length(matched),
                  "folders_unmatched" => length(unmatched),
                  "folders_with_errors" => length(errored),
                  "files_attached" => matched |> Enum.map(&Map.get(&1, "attached", 0)) |> Enum.sum(),
                  "files_skipped" => matched |> Enum.map(&Map.get(&1, "skipped", 0)) |> Enum.sum(),
                  "pool_files_ignored" => length(pool_files),
                  "unmatched" => Enum.map(unmatched, &(&1["folder"] <> ": " <> &1["detail"])),
                  "errors" => Enum.flat_map(errored, fn o -> Enum.map(o["errors"], &(o["folder"] <> ": " <> &1)) end)
                }
                cleanup.(package)
                render =
                  list.("Document intake", [
                    ["Loan folders matched", summary["folders_matched"]],
                    ["Loan folders unmatched", summary["folders_unmatched"]],
                    ["Folders with file errors", summary["folders_with_errors"]],
                    ["Files attached", summary["files_attached"]],
                    ["Files skipped (already present)", summary["files_skipped"]],
                    ["Pool files ignored (00_*)", summary["pool_files_ignored"]],
                    ["Unmatched detail", Enum.join(summary["unmatched"], " | ")],
                    ["Error detail", Enum.join(summary["errors"], " | ")]
                  ])
                result = Map.put(summary, "render_component", render)
                if summary["folders_matched"] + summary["folders_unmatched"] == 0 or summary["folders_unmatched"] + summary["folders_with_errors"] > 0 do
                  {:failed, result}
                else
                  {:completed, result}
                end

              {:error, reason} ->
                {:failed, %{"reason" => inspect(reason), "render_component" => list.("Document intake", [["Refused", inspect(reason)]])}}
            end
          rescue
            error -> {:failed, %{"reason" => Exception.message(error), "render_component" => list.("Document intake", [["Crashed", Exception.message(error)]])}}
          after
            try do
              cleanup.(%{"workspace" => Path.join([System.tmp_dir!(), "dash_zip_package", to_string(ctx.run_id)])})
              if deal_id, do: merge_udfd.(Dash.Applications.get_application!(deal_id), %{"mf_run_lock" => ""})
            rescue
              _ -> :ok
            end
          end
        end
      ]

      [[load_deal_step, intake_step], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.Executors.DAG,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
