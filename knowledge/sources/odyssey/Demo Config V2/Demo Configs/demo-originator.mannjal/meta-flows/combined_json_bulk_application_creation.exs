# MetaFlow: create multiple applications from an outer ZIP of per-case ZIP packages.
#
# Outer package:
#   demo-cases/
#     CASE_01.zip
#     CASE_02.zip
#
# Each case ZIP must contain exactly one metaflow_case_payload.json. That JSON is
# the combined application export and uses its top-level `attachments` list as the
# authoritative file manifest. Nested `attachments` arrays reuse those paths.
#
# Applications are created under the fixed product ID below. A blank
# lender_unique_id is replaced with the stable inner-ZIP basename. Exported
# database IDs and timestamps are removed before the application payload is
# inserted.

product_id = "43e07f33-6fc5-4806-ac0d-f72f9c5a6c23"

inputs = [
  [
    :form,
    "case_batch",
    "Case batch ZIP",
    [
      ["files", "Case batch ZIP", "files"]
    ]
  ]
]

# Import applications as archived records, then review the whole batch.
# Approval activates successful imports; rejection leaves them archived.

roles = [
  ["viewer", ["view"]],
  ["operator", ["view", "create", "pause", "resume", "cancel", "retry"]]
]

handlers = [
  [
    "status",
    quote do
      fn %{"meta_flow_run" => run, "workflow_state" => state} ->
        {:response, %{"status" => run["status"], "workflow_status" => state["status"]}}
      end
    end
  ],
  [
    "result",
    quote do
      fn %{"meta_flow_run" => run, "workflow_state" => state} ->
        if run["status"] in ["COMPLETED", "EXECUTION_FAILED"] do
          {:response,
           get_in(state, ["steps", "cleanup_files", "result"]) ||
             get_in(state, ["steps", "summarize_cases", "result"])}
        else
          {:pending, %{"status" => run["status"]}}
        end
      end
    end
  ]
]

case_importer_ast =
  quote do
    fn case_zip, product_id, run_id, case_index ->
      dispatch = fn dispatch, operation, arguments ->
        case {operation, arguments} do
          {:import, [case_zip, product_id, run_id, case_index]} ->
            nested_inputs = %{"case_zip" => %{"files" => [case_zip]}}

            case Dash.MetaFlows.Extensions.ZipPackage.inspect(nested_inputs,
                   run_id: "#{run_id}-case-#{case_index}",
                   zip_path: ["case_zip", "files"],
                   extract_dir: "combined-json-case-#{case_index}"
                 ) do
              {:ok, package} ->
                try do
                  with :ok <- dispatch.(dispatch, :validate_product_id, [product_id]),
                       {:ok, source} <- dispatch.(dispatch, :parse_case, [package, case_zip]),
                       {:ok, prepared} <- dispatch.(dispatch, :prepare_case, [source, product_id]),
                       {:ok, application} <-
                         dispatch.(dispatch, :create_application, [prepared.application]),
                       :ok <-
                         dispatch.(dispatch, :insert_payload, [application, prepared.payload]) do
                    {:ok,
                     %{
                       "status" => "success",
                       "case_number" => case_index,
                       "case_zip" => Path.basename(case_zip["filename"] || ""),
                       "application_id" => application.id,
                       "lender_unique_id" => application.lender_unique_id,
                       "primary_borrower" => application.primary_borrower,
                       "attachment_count" => prepared.attachment_count,
                       "skipped_attachment_reference_count" =>
                         prepared.skipped_attachment_reference_count
                     }}
                  else
                    {:error, reason} when is_map(reason) ->
                      {:error,
                       reason
                       |> Map.put_new("status", "failed")
                       |> Map.put_new("case_number", case_index)
                       |> Map.put_new("case_zip", Path.basename(case_zip["filename"] || ""))}

                    {:error, reason} ->
                      {:error,
                       %{
                         "status" => "failed",
                         "case_number" => case_index,
                         "case_zip" => Path.basename(case_zip["filename"] || ""),
                         "error" => inspect(reason)
                       }}
                  end
                rescue
                  error ->
                    {:error,
                     %{
                       "status" => "failed",
                       "case_number" => case_index,
                       "case_zip" => Path.basename(case_zip["filename"] || ""),
                       "error" => Exception.message(error)
                     }}
                catch
                  kind, reason ->
                    {:error,
                     %{
                       "status" => "failed",
                       "case_number" => case_index,
                       "case_zip" => Path.basename(case_zip["filename"] || ""),
                       "error" => inspect({kind, reason})
                     }}
                end

              {:error, reason} ->
                {:error,
                 %{
                   "status" => "failed",
                   "case_number" => case_index,
                   "case_zip" => Path.basename(case_zip["filename"] || ""),
                   "error" => inspect(reason)
                 }}
            end

          {:validate_product_id, [product_id]} when product_id in [nil, ""] ->
            {:error, %{"status" => "failed", "error" => "application.product_id is required"}}

          {:validate_product_id, [_product_id]} ->
            :ok

          {:parse_case, [%{"files" => files}, case_zip]} ->
            json_files =
              Enum.filter(files, fn file ->
                Path.basename(file["filename"] || "") == "metaflow_case_payload.json"
              end)

            case json_files do
              [json_file] ->
                payload = json_file["path"] |> File.read!() |> JSON.decode!()

                if is_map(payload) do
                  {:ok,
                   %{
                     "case_zip" => case_zip,
                     "files" => files,
                     "payload" => payload
                   }}
                else
                  {:error,
                   %{
                     "status" => "failed",
                     "error" => "metaflow_case_payload.json must contain one JSON object"
                   }}
                end

              [] ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "case ZIP is missing metaflow_case_payload.json"
                 }}

              _many ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "case ZIP must contain exactly one metaflow_case_payload.json"
                 }}
            end

          {:prepare_case,
           [%{"case_zip" => case_zip, "files" => files, "payload" => source}, product_id]} ->
            manifest = Map.get(source, "attachments")

            cond do
              not is_list(manifest) ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "combined JSON attachments must be a list of relative file paths"
                 }}

              not Enum.all?(manifest, &dispatch.(dispatch, :valid_relative_path, [&1])) ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "combined JSON contains an invalid attachment path"
                 }}

              true ->
                manifest = Enum.uniq(manifest)

                with {:ok, application} <-
                       dispatch.(dispatch, :build_application, [source, case_zip, product_id]),
                     {:ok, resolved_files} <-
                       dispatch.(dispatch, :resolve_manifest_files, [manifest, files]),
                     {:ok, uploaded} <- dispatch.(dispatch, :upload_files, [resolved_files]),
                     {:ok, payload, skipped_count} <-
                       dispatch.(dispatch, :build_payload, [source, uploaded]) do
                  {:ok,
                   %{
                     application: application,
                     payload: payload,
                     attachment_count: map_size(uploaded),
                     skipped_attachment_reference_count: skipped_count
                   }}
                end
            end

          {:valid_relative_path, [value]} when is_binary(value) and value != "" ->
            Path.type(value) == :relative and
              ".." not in Path.split(value) and
              not String.starts_with?(value, ".")

          {:valid_relative_path, [_value]} ->
            false

          {:resolve_manifest_files, [manifest, files]} ->
            Enum.reduce_while(manifest, {:ok, %{}}, fn reference, {:ok, resolved} ->
              matches =
                Enum.filter(files, fn file ->
                  filename = file["filename"] || ""
                  filename == reference or String.ends_with?(filename, "/" <> reference)
                end)

              case matches do
                [file] ->
                  {:cont, {:ok, Map.put(resolved, reference, file)}}

                [] ->
                  {:halt,
                   {:error,
                    %{
                      "status" => "failed",
                      "error" => "an attachment declared by the combined JSON is missing",
                      "attachment" => reference
                    }}}

                _many ->
                  {:halt,
                   {:error,
                    %{
                      "status" => "failed",
                      "error" => "an attachment path matches more than one packaged file",
                      "attachment" => reference
                    }}}
              end
            end)

          {:upload_files, [resolved_files]} ->
            Enum.reduce_while(resolved_files, {:ok, %{}}, fn {reference, file}, {:ok, uploaded} ->
              case Dash.MetaFlows.MaterializedFileUploader.upload(%{
                     "path" => file["path"],
                     "name" => Path.basename(file["filename"] || reference)
                   }) do
                {:ok, attachment} ->
                  {:cont, {:ok, Map.put(uploaded, reference, attachment)}}

                {:error, reason} ->
                  {:halt,
                   {:error,
                    %{
                      "status" => "failed",
                      "error" => "could not upload a packaged attachment: #{inspect(reason)}"
                    }}}
              end
            end)

          {:build_application, [source, case_zip, product_id]} ->
            cleaned = dispatch.(dispatch, :sanitize_export, [source])
            source_hook = Map.get(cleaned, "lender_unique_id")

            lender_unique_id =
              if is_binary(source_hook) and String.trim(source_hook) != "" do
                String.trim(source_hook)
              else
                case_zip
                |> Map.get("filename", "")
                |> Path.basename()
                |> Path.rootname()
              end

            primary_borrower = Map.get(cleaned, "primary_borrower")

            cond do
              lender_unique_id == "" ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "case ZIP filename cannot produce a lender_unique_id"
                 }}

              not is_binary(primary_borrower) or String.trim(primary_borrower) == "" ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "combined JSON primary_borrower is required"
                 }}

              true ->
                application =
                  cleaned
                  |> Map.take([
                    "status",
                    "priority",
                    "primary_borrower",
                    "primary_borrower_phone_number",
                    "branch_name",
                    "udfd"
                  ])
                  |> Map.put("product_id", product_id)
                  |> Map.put("lender_unique_id", lender_unique_id)
                  |> Map.put("archived", true)

                {:ok, application}
            end

          {:build_payload, [source, uploaded]} ->
            all_references = dispatch.(dispatch, :attachment_references, [source])

            skipped_count =
              all_references
              |> Enum.reject(&Map.has_key?(uploaded, &1))
              |> Enum.uniq()
              |> length()

            payload =
              source
              |> then(&dispatch.(dispatch, :replace_attachments, [&1, uploaded]))
              |> then(&dispatch.(dispatch, :sanitize_export, [&1]))
              |> Map.take([
                "attachments",
                "loan_requirement",
                "sanction_details",
                "repayment_info",
                "disbursal_details",
                "loan_application_fee",
                "property_info",
                "vehicle_info",
                "companies",
                "partnership_firms",
                "sole_proprietorships",
                "borrowers"
              ])

            {:ok, payload, skipped_count}

          {:attachment_references, [value]} when is_list(value) ->
            Enum.flat_map(value, &dispatch.(dispatch, :attachment_references, [&1]))

          {:attachment_references, [value]} when is_map(value) ->
            Enum.flat_map(value, fn
              {"attachments", attachments} when is_list(attachments) ->
                attachments
                |> Enum.filter(&is_binary/1)
                |> Kernel.++(
                  Enum.flat_map(attachments, &dispatch.(dispatch, :attachment_references, [&1]))
                )

              {_key, child} ->
                dispatch.(dispatch, :attachment_references, [child])
            end)

          {:attachment_references, [_value]} ->
            []

          {:replace_attachments, [value, uploaded]} when is_list(value) ->
            Enum.map(value, &dispatch.(dispatch, :replace_attachments, [&1, uploaded]))

          {:replace_attachments, [value, uploaded]} when is_map(value) ->
            Map.new(value, fn
              {"attachments", references} when is_list(references) ->
                attachments =
                  references
                  |> Enum.filter(&is_binary/1)
                  |> Enum.flat_map(fn reference ->
                    case Map.get(uploaded, reference) do
                      nil -> []
                      attachment -> [attachment]
                    end
                  end)
                  |> Map.new(&{&1["s3_path"], &1})

                {"attachments", attachments}

              {key, child} ->
                {key, dispatch.(dispatch, :replace_attachments, [child, uploaded])}
            end)

          {:replace_attachments, [value, _uploaded]} ->
            value

          {:normalize_address, [address]} when is_map(address) ->
            dispatch.(dispatch, :sanitize_export, [address])

          {:normalize_address, [address]} when is_binary(address) ->
            parts = address |> String.split(",") |> Enum.map(&String.trim/1)
            locality = Enum.at(parts, -2)
            state_and_pincode = List.last(parts) || ""

            case Regex.run(~r/^(.+?)\s+(\d{6})$/, state_and_pincode, capture: :all_but_first) do
              [state, pincode] when is_binary(locality) and locality != "" ->
                %{
                  "address" => address,
                  "city" => locality,
                  "district" => locality,
                  "state" => String.trim(state),
                  "pincode" => String.to_integer(pincode)
                }

              _other ->
                address
            end

          {:normalize_address, [address]} ->
            address

          {:sanitize_export,
           [%{"calendar" => _calendar, "year" => year, "month" => month, "day" => day}]}
          when is_integer(year) and is_integer(month) and is_integer(day) ->
            case Date.new(year, month, day) do
              {:ok, date} -> Date.to_iso8601(date)
              {:error, _reason} -> nil
            end

          {:sanitize_export, [value]} when is_list(value) ->
            Enum.map(value, &dispatch.(dispatch, :sanitize_export, [&1]))

          {:sanitize_export, [value]} when is_map(value) ->
            Enum.reduce(value, %{}, fn {key, child}, cleaned ->
              key_text = to_string(key)

              if key_text in ["id", "inserted_at", "updated_at", "__meta__", "__struct__"] or
                   String.ends_with?(key_text, "_id") do
                cleaned
              else
                case key_text do
                  address_key when address_key in ["current_address", "permanent_address"] ->
                    Map.put(cleaned, key, dispatch.(dispatch, :normalize_address, [child]))

                  "monthly_obligations" ->
                    amount =
                      case child do
                        %{"amount" => value} -> value
                        %{amount: value} -> value
                        value when is_integer(value) or is_float(value) or is_binary(value) -> value
                        _other -> nil
                      end

                    if is_nil(amount) or
                         (is_binary(amount) and String.trim(amount) == "") do
                      cleaned
                    else
                      Map.put(cleaned, key, to_string(amount))
                    end

                  "outstanding_amount" ->
                    case dispatch.(dispatch, :sanitize_export, [child]) do
                      money when is_map(money) ->
                        amount = Map.get(money, "amount") || Map.get(money, :amount)
                        currency = Map.get(money, "currency") || Map.get(money, :currency)

                        if (is_integer(amount) or is_float(amount)) and is_binary(currency) and
                             String.trim(currency) != "" do
                          Map.put(cleaned, key, money)
                        else
                          cleaned
                        end

                      _other ->
                        cleaned
                    end

                  "repayment_tenure" ->
                    case dispatch.(dispatch, :sanitize_export, [child]) do
                      tenure when is_map(tenure) and map_size(tenure) > 0 ->
                        Map.put(cleaned, key, tenure)

                      _other ->
                        cleaned
                    end

                  "distance_from_branch" ->
                    distance =
                      case child do
                        value when is_integer(value) -> value
                        value when is_float(value) -> round(value)
                        value when is_binary(value) ->
                          case Float.parse(String.trim(value)) do
                            {parsed, ""} -> round(parsed)
                            _other -> nil
                          end

                        _other -> nil
                      end

                    if is_integer(distance) do
                      Map.put(cleaned, key, distance)
                    else
                      cleaned
                    end

                  _other ->
                    case dispatch.(dispatch, :sanitize_export, [child]) do
                      nil -> cleaned
                      sanitized -> Map.put(cleaned, key, sanitized)
                    end
                end
              end
            end)

          {:sanitize_export, [value]} ->
            value

          {:create_application, [attrs]} ->
            with {:ok, attrs} <- dispatch.(dispatch, :put_initial_stage_attrs, [attrs]) do
              result =
                Dash.NetworkUtils.update_version(
                  fn product ->
                    changeset =
                      Dash.Applications.change_application(
                        %Dash.Applications.Application{product_id: product.id},
                        attrs
                      )

                    Dash.Applications.create_application(
                      product,
                      changeset,
                      dispatch.(dispatch, :log_info, ["application_created"])
                    )
                  end,
                  attrs["product_id"],
                  :application_only
                )

              case result do
                {:ok, {:ok, %Dash.Applications.Application{} = application}} -> {:ok, application}
                {:ok, %Dash.Applications.Application{} = application} -> {:ok, application}
                %Dash.Applications.Application{} = application -> {:ok, application}
                {:error, reason} -> {:error, %{"status" => "failed", "error" => inspect(reason)}}
                other -> {:error, %{"status" => "failed", "error" => inspect(other)}}
              end
            end

          {:put_initial_stage_attrs, [attrs]} ->
            product = Dash.Products.get_product_details!(attrs["product_id"])

            case Dash.Applications.Stages.first(product.application_requirements) do
              {:ok, first_stage_name} ->
                completed_stage = String.trim(first_stage_name)

                stage_meta = %{
                  "user" => "System",
                  "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second),
                  "user_meta" => %{
                    "name" => "System",
                    "email" => "system@mannjal.com",
                    "id" => "system",
                    "mobile" => "",
                    "organisation" => "Mannjal"
                  }
                }

                {:ok,
                 attrs
                 |> Map.put("completed_stage", completed_stage)
                 |> Map.put("stages_meta", %{completed_stage => stage_meta})}

              {:error, :missing_stages} ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => "product has no configured application stages",
                   "product_id" => attrs["product_id"]
                 }}
            end

          {:insert_payload, [application, payload]} ->
            try do
              Dash.OpenAICaller.mark_application_as_gpt_extraction_started(application)
              Dash.NetworkUtils.update_version(application.id)
              current = Dash.Applications.get_application!(application.id)

              if current.gpt_extract != true and current.extraction_status == "IN_PROGRESS" do
                Dash.OpenAICaller.insert_juice_to_db(payload, application.id)
                Dash.Extractor.Attachments.register(current, payload)
                Dash.OpenAICaller.mark_application_as_gpt_extracted(current)
              end

              :ok
            rescue
              error ->
                {:error,
                 %{
                   "status" => "failed",
                   "error" => Exception.message(error),
                   "application_id" => application.id
                 }}
            end

          {:log_info, [event_name]} ->
            %{
              skip: true,
              event_name: event_name,
              log_values: %{user_name: "MetaFlow", user_role_name: "Automation"}
            }
        end
      end

      dispatch.(dispatch, :import, [case_zip, product_id, run_id, case_index])
    end
  end

approval_form_ast =
  quote do
    fn _inputs, step_results, current_user, saved_item, ctx ->
      workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
      run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)
      allowed? = Dash.MetaFlows.user_can_meta_flow?(current_user, run.meta_flow_id, :create)
      summary = Map.fetch!(step_results, "summarize_cases")

      if allowed? and is_map(saved_item) and saved_item["decision"] in ["Approve", "Reject"] do
        {:completed,
         %{
           "decision" => saved_item["decision"],
           "reviewed_by" => current_user.id,
           "reviewed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        actions =
          if allowed? do
            Enum.map([{"Approve batch", "Approve"}, {"Reject batch", "Reject"}], fn {label, decision} ->
              [
                "live_component",
                %{
                  module: DashWeb.Components.ActionButtonComponent,
                  id: "batch-approval-#{ctx.run_id}-#{decision}",
                  label: label,
                  data: %{"decision" => decision},
                  fun: fn data, _application, _user -> {:saved, data} end
                }
              ]
            end)
          else
            [["text", "A user with permission to create MetaFlow runs must review this batch."]]
          end

        {:waiting,
         [
           "layout",
           "Review imported applications",
           [
             "multi",
             [
               [
                 "list",
                 [
                   "Batch summary",
                   [
                     ["Cases", summary["total"]],
                     ["Ready for approval", summary["succeeded"]],
                     ["Failed imports", summary["failed"]]
                   ]
                 ]
               ],
               ["text", "Approve activates successful imports. Reject keeps the batch archived. Failed imports remain archived."]
             ] ++ actions
           ]
         ]}
      end
    end
  end

approval_form_encoded = approval_form_ast |> :erlang.term_to_binary() |> Base.encode64()

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, workflow_state, _application ->
      product_id = unquote(product_id)
      importer = unquote(case_importer_ast)

      inspect_result =
        get_in(workflow_state || %{}, ["steps", "inspect_batch", "result"]) || %{}

      case_zips =
        inspect_result
        |> Map.get("files", [])
        |> Enum.filter(fn file ->
          filename = file["filename"] || ""
          basename = Path.basename(filename)

          String.downcase(Path.extname(filename)) == ".zip" and
            not String.starts_with?(basename, ".") and
            "__MACOSX" not in Path.split(filename)
        end)
        |> Enum.sort_by(&Map.get(&1, "filename", ""))

      list = fn title, rows -> ["list", [title, rows]] end

      application_link = fn application_id ->
        if is_binary(application_id) and application_id != "" and is_binary(product_id) and
             product_id != "" do
          [
            "button_link",
            String.slice(application_id, 0, 8),
            "/products/#{product_id}/applications/#{application_id}"
          ]
        else
          "n/a"
        end
      end

      normalize_result = fn
        result when is_map(result) -> result
        reason -> %{"status" => "failed", "error" => inspect(reason)}
      end

      batch_render = fn result ->
        list.("Combined JSON case batch", [
          ["ZIP", get_in(result, ["zip", "filename"]) || "n/a"],
          ["Case ZIPs", Map.get(result, "case_zip_count", 0)]
        ])
      end

      case_render = fn result ->
        list.("Application creation", [
          ["Case", Map.get(result, "case_number") || "n/a"],
          ["Status", Map.get(result, "status") || "failed"],
          ["Case ZIP", Map.get(result, "case_zip") || "n/a"],
          ["Application", application_link.(Map.get(result, "application_id"))],
          ["Case hook", Map.get(result, "lender_unique_id") || "n/a"],
          ["Borrower", Map.get(result, "primary_borrower") || "n/a"],
          ["Attachments", Map.get(result, "attachment_count") || 0],
          [
            "Skipped stale attachment references",
            Map.get(result, "skipped_attachment_reference_count") || 0
          ],
          ["Error", Map.get(result, "error") || ""]
        ])
      end

      summary_render = fn summary ->
        list.("Bulk application summary", [
          ["Cases", Map.get(summary, "total", 0)],
          ["Succeeded", Map.get(summary, "succeeded", 0)],
          ["Failed", Map.get(summary, "failed", 0)],
          [
            "Skipped stale attachment references",
            Map.get(summary, "skipped_attachment_reference_count", 0)
          ]
        ])
      end

      case_steps =
        case_zips
        |> Enum.with_index(1)
        |> Enum.map(fn {case_zip, index} ->
          previous_step = if index == 1, do: "inspect_batch", else: "create_case_#{index - 1}"

          [
            "create_case_#{index}",
            "Create application #{index}",
            [[previous_step]],
            fn _wi, _step_results, _message, ctx ->
              case importer.(case_zip, product_id, ctx.run_id, index) do
                {:ok, result} ->
                  {:ok, Map.put(result, "render_component", case_render.(result))}

                {:error, reason} ->
                  result = normalize_result.(reason)
                  {:error, Map.put(result, "render_component", case_render.(result))}
              end
            end
          ]
        end)

      approval_step = [
        "approval_gate",
        "Review and activate batch",
        [["summarize_cases"]],
        fn _wi, step_results, message, ctx ->
          try do
            summary = Map.fetch!(step_results, "summarize_cases")
            decision = if is_map(message), do: Map.get(message, "form_result"), else: nil

            cond do
              summary["succeeded"] == 0 ->
                {:ok, %{"decision" => "No successful imports", "activated" => 0}}

              is_map(decision) and decision["decision"] in ["Approve", "Reject"] ->
                reviewer = Dash.Accounts.get_user!(Map.fetch!(decision, "reviewed_by"))
                workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
                run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)

                if Dash.MetaFlows.user_can_meta_flow?(reviewer, run.meta_flow_id, :create) do
                  if decision["decision"] == "Reject" do
                    {:ok, Map.put(decision, "activated", 0)}
                  else
                    result =
                      Dash.Repo.transaction(fn ->
                        summary["results"]
                        |> Enum.filter(&(&1["status"] == "success"))
                        |> Enum.map(fn result ->
                          application = Dash.Applications.get_application!(result["application_id"])

                          if application.product_id != product_id or application.gpt_extract != true or
                               application.extraction_status != "COMPLETED" do
                            Dash.Repo.rollback("An application is no longer ready for activation")
                          end

                          case Dash.NetworkUtils.update_version(
                                 fn product ->
                                   application
                                   |> Dash.Applications.change_application(%{
                                     "archived" => false,
                                     "version" => product.version
                                   })
                                   |> Dash.Applications.update_application()
                                 end,
                                 product_id,
                                 :application_only
                               ) do
                            {:ok, updated} -> updated.id
                            other -> Dash.Repo.rollback(other)
                          end
                        end)
                      end)

                    case result do
                      {:ok, ids} ->
                        {:ok, Map.put(decision, "activated", length(ids))}

                      {:error, reason} ->
                        {:error,
                         Map.merge(decision, %{
                           "status" => "failed",
                           "error" => inspect(reason),
                           "activated" => 0
                         })}
                    end
                  end
                else
                  {:waiting, ["form", unquote(approval_form_encoded)], %{"status" => "waiting"}}
                end

              true ->
                {:waiting, ["form", unquote(approval_form_encoded)], %{"status" => "waiting"}}
            end
          rescue
            error ->
              {:error, %{"status" => "failed", "error" => Exception.message(error), "activated" => 0}}
          end
        end
      ]

      case_step_ids = Enum.map(case_steps, fn [step_id | _rest] -> step_id end)
      summary_dependencies = if case_step_ids == [], do: ["inspect_batch"], else: case_step_ids

      [
        [
          [
            "inspect_batch",
            "Inspect combined JSON case batch",
            [[]],
            fn wi, _step_results, _message, ctx ->
              workspace = Path.join([System.tmp_dir!(), "dash_zip_package", ctx.run_id])

              case Dash.MetaFlows.Extensions.ZipPackage.inspect(wi,
                     run_id: ctx.run_id,
                     workspace: workspace,
                     zip_path: ["case_batch", "files"],
                     extract_dir: "combined-json-batch"
                   ) do
                {:ok, result} ->
                  packaged_cases =
                    result
                    |> Map.get("files", [])
                    |> Enum.count(fn file ->
                      filename = file["filename"] || ""
                      String.downcase(Path.extname(filename)) == ".zip" and
                        "__MACOSX" not in Path.split(filename)
                    end)

                  result = Map.put(result, "case_zip_count", packaged_cases)

                  if packaged_cases == 0 do
                    {:error,
                     result
                     |> Map.put("status", "failed")
                     |> Map.put("error", "batch ZIP does not contain any case ZIP files")
                     |> Map.put("render_component", batch_render.(result))}
                  else
                    {:ok, Map.put(result, "render_component", batch_render.(result))}
                  end

                {:error, reason} ->
                  result =
                    reason
                    |> normalize_result.()
                    |> Map.put("status", "failed")
                    |> Map.put("workspace", workspace)

                  {:error, Map.put(result, "render_component", batch_render.(result))}
              end
            end
          ]
        ] ++
          case_steps ++
          [
            [
              "summarize_cases",
              "Summarize application creation",
              [summary_dependencies],
              fn _wi, step_results, _message, _ctx ->
                inspect_result = Map.get(step_results, "inspect_batch", %{})

                results =
                  step_results
                  |> Enum.filter(fn {step_id, _result} ->
                    String.starts_with?(step_id, "create_case_")
                  end)
                  |> Enum.sort_by(fn {step_id, _result} ->
                    step_id
                    |> String.replace_prefix("create_case_", "")
                    |> Integer.parse()
                    |> case do
                      {index, ""} -> index
                      _other -> 0
                    end
                  end)
                  |> Enum.map(fn {_step_id, result} -> result end)

                summary = %{
                  "status" => "completed",
                  "total" => length(results),
                  "succeeded" => Enum.count(results, &(Map.get(&1, "status") == "success")),
                  "failed" => Enum.count(results, &(Map.get(&1, "status") != "success")),
                  "skipped_attachment_reference_count" =>
                    Enum.sum(
                      Enum.map(
                        results,
                        &(Map.get(&1, "skipped_attachment_reference_count") || 0)
                      )
                    ),
                  "results" => results
                }

                summary =
                  if inspect_result["status"] == "failed" do
                    summary
                    |> Map.put("status", "failed")
                    |> Map.put("error", inspect_result["error"])
                  else
                    summary
                  end

                summary = Map.put(summary, "render_component", summary_render.(summary))

                if summary["status"] == "failed" or summary["failed"] > 0 do
                  {:error, summary}
                else
                  {:ok, summary}
                end
              end
            ],
            approval_step,
            [
              "cleanup_files",
              "Clean up temporary files",
              [["approval_gate"]],
              fn _wi, step_results, _message, _ctx ->
                inspect_result = Map.fetch!(step_results, "inspect_batch")
                workspace = Map.fetch!(inspect_result, "workspace")
                summary = Map.fetch!(step_results, "summarize_cases")
                approval = Map.fetch!(step_results, "approval_gate")
                summary = Map.put(summary, "approval", approval)

                summary =
                  if approval["status"] == "failed" do
                    summary
                    |> Map.put("status", "failed")
                    |> Map.put("error", approval["error"])
                  else
                    summary
                  end

                # Case directories are siblings of the batch directory. Keep them
                # until every case has finished and its summary is saved.
                case_zips
                |> Enum.with_index(1)
                |> Enum.each(fn {_case_zip, index} ->
                  Dash.MetaFlows.Extensions.Extractor.cleanup_workspace("#{workspace}-case-#{index}")
                end)

                Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(inspect_result)

                if summary["status"] == "failed" do
                  {:failed, summary}
                else
                  Dash.MetaFlows.Extensions.StepSummary.terminal_result(summary)
                end
              end
            ]
          ],
        %{}
      ]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
