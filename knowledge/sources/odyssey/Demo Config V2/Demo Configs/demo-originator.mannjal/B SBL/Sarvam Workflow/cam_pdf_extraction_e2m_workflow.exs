# B SBL product workflow — upload via Product → Workflows
# Workflow stub: "cam-pdf-extraction-e2m"
#
# E2m is the best-performing frozen cross-CAM benchmark variant as of 2026-08-14.
# It uses one Sarvam Document AI Extract job per input PDF part (maximum 10 pages),
# the position-aware extraction schema, and the deterministic candidate-preserving
# E2m merge. This workflow is deliberately separate from cam-pdf-extraction.
#
# INPUT
# %{
#   "application_id" => "<application UUID>",
#   "cam_attachment_ids" => ["<complete unsplit CAM PDF attachment key>"]
# }
#
# Pass one unsplit CAM PDF. The workflow counts its pages and creates ordered
# chunks of at most 10 pages before submitting one Extract job per chunk.
# Configure IntegrationSecrets type SARVAM_API_CONFIG, stub DEFAULT, with
# {"api_key":"..."}; SARVAM_API_KEY is supported as a local fallback.
#
# OUTPUT
# - cam_e2m_extraction.json: canonical CAM schema used by the evaluated E2m pipeline
# - cam_e2m_raw_merged.json: merged provider result
# - cam_e2m_annotations.json: field-level Sarvam annotations by page chunk
# - cam_e2m_candidate_ledger.json: flattened field provenance
# - cam_e2m_manifest.json: job, input, schema and artifact audit metadata
#
# All artifacts are stored on the workflow run and published to Application
# attachments. Provider jobs are checkpointed independently per PDF part.
# This config never logs or persists Sarvam credentials.

e2m_schema_gzip_base64 =
  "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"

e2m_merge_source_gzip_base64 =
  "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"

workflow_version = "e2m-deployment-v1.2.3"
schema_version = "e2-position-aware"
poll_interval_seconds = 10
max_polls = 120
http_timeout_ms = 180_000
max_chunk_slots = 25

dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, application ->
      version = unquote(workflow_version)
      schema_profile = unquote(schema_version)
      poll_seconds = unquote(poll_interval_seconds)
      poll_limit = unquote(max_polls)
      timeout_ms = unquote(http_timeout_ms)
      chunk_slot_limit = unquote(max_chunk_slots)
      schema_gzip_b64 = unquote(e2m_schema_gzip_base64)
      merge_source_gzip_b64 = unquote(e2m_merge_source_gzip_base64)

      persisted_steps = Map.get(workflow_state || %{}, "steps", %{})

      prepared_chunk_count =
        get_in(persisted_steps, ["e2m_split_0", "result", "chunk_count"]) || 0

      file_utils = Dash.Integrations.Utils.FileUtils

      safe_string = fn
        nil -> nil
        value when is_binary(value) -> value
        value when is_atom(value) -> Atom.to_string(value)
        value -> to_string(value)
      end

      nonblank? = fn value ->
        is_binary(value) and String.trim(value) != ""
      end

      render = fn title, rows ->
        ["list", [title, rows]]
      end

      gunzip64 = fn encoded ->
        with {:ok, compressed} <- Base.decode64(encoded) do
          {:ok, :zlib.gunzip(compressed)}
        else
          _ -> {:error, "embedded_asset_invalid"}
        end
      end

      schema_result =
        with {:ok, bytes} <- gunzip64.(schema_gzip_b64),
             {:ok, schema} when is_map(schema) <- Jason.decode(bytes) do
          {:ok, schema, bytes}
        else
          _ -> {:error, "E2M_SCHEMA_INVALID"}
        end

      extract_urls = fn raw ->
        cond do
          is_list(raw) ->
            Enum.flat_map(raw, fn
              url when is_binary(url) ->
                [url]

              {url, _} when is_binary(url) ->
                [url]

              {url, _, _} when is_binary(url) ->
                [url]

              map when is_map(map) ->
                url =
                  Map.get(map, "url") || Map.get(map, :url) ||
                    Map.get(map, "file_url") || Map.get(map, :file_url) ||
                    Map.get(map, "download_url") || Map.get(map, :download_url)

                if is_binary(url), do: [url], else: []

              _ ->
                []
            end)

          is_map(raw) ->
            raw
            |> Map.values()
            |> Enum.flat_map(fn
              url when is_binary(url) ->
                [url]

              map when is_map(map) ->
                url =
                  Map.get(map, "url") || Map.get(map, :url) ||
                    Map.get(map, "file_url") || Map.get(map, :file_url) ||
                    Map.get(map, "download_url") || Map.get(map, :download_url)

                if is_binary(url), do: [url], else: []

              _ ->
                []
            end)

          is_binary(raw) ->
            [raw]

          true ->
            []
        end
      end

      file_field = fn info, key ->
        atom_key =
          try do
            String.to_existing_atom(to_string(key))
          rescue
            _ -> nil
          end

        Map.get(info || %{}, key) ||
          Map.get(info || %{}, to_string(key)) ||
          (atom_key && Map.get(info || %{}, atom_key))
      end

      attachment_map = fn app ->
        Map.get(app || %{}, :attachments) || Map.get(app || %{}, "attachments") || %{}
      end

      load_application = fn application_id ->
        candidate = application

        cond do
          is_map(candidate) and
              to_string(Map.get(candidate, :id) || Map.get(candidate, "id")) ==
                to_string(application_id) ->
            {:ok, candidate}

          true ->
            try do
              {:ok, Dash.Applications.get_application!(application_id)}
            rescue
              _ -> {:error, "APPLICATION_NOT_FOUND"}
            end
        end
      end

      resolve_attachment = fn app, attachment_id ->
        attachments = attachment_map.(app)
        id = to_string(attachment_id || "")

        cond do
          id == "" ->
            {:error, "ATTACHMENT_ID_MISSING"}

          Map.has_key?(attachments, id) ->
            {:ok, id, Map.get(attachments, id)}

          Map.has_key?(attachments, attachment_id) ->
            {:ok, id, Map.get(attachments, attachment_id)}

          true ->
            {:error, "ATTACHMENT_NOT_FOUND"}
        end
      end

      fetch_attachment = fn key, descriptor ->
        try do
          urls =
            %{key => descriptor}
            |> file_utils.get_file_urls_with_file_name()
            |> extract_urls.()

          case urls do
            [url | _] when is_binary(url) and url != "" ->
              case Finch.build(:get, url, [])
                   |> Finch.request(Dash.Finch, receive_timeout: timeout_ms) do
                {:ok, %Finch.Response{status: status, body: bytes}}
                when status in 200..299 and is_binary(bytes) and byte_size(bytes) > 0 ->
                  {:ok, bytes}

                {:ok, %Finch.Response{status: status}} ->
                  {:error, "ATTACHMENT_DOWNLOAD_HTTP_#{status}"}

                {:error, reason} ->
                  {:error, "ATTACHMENT_DOWNLOAD_FAILED: #{inspect(reason)}"}
              end

            _ ->
              {:error, "ATTACHMENT_URL_UNAVAILABLE"}
          end
        rescue
          error -> {:error, "ATTACHMENT_DOWNLOAD_FAILED: #{Exception.message(error)}"}
        end
      end

      schedule = fn ctx, step_id ->
        Dash.Automation.Workflows.DAGExecutor.create_message(
          ctx.run_id,
          %{"step_id" => step_id, "wakeup" => true},
          type: "scheduled_message",
          deliver_at: DateTime.add(DateTime.utc_now(), poll_seconds, :second),
          orchestrator: ctx.orchestrator
        )
      end

      store_bytes = fn bytes, content_type, filename ->
        response = %Finch.Response{
          status: 200,
          headers: [
            {"content-type", content_type},
            {"content-disposition", "attachment; filename=\"#{filename}\""},
            {"content-length", Integer.to_string(byte_size(bytes))}
          ],
          body: bytes
        }

        try do
          case file_utils.upload_response_attachment(response, filename) do
            map when is_map(map) and map_size(map) > 0 ->
              {:ok, map}

            _ ->
              case file_utils.upload_response_attachment(response) do
                map when is_map(map) and map_size(map) > 0 -> {:ok, map}
                _ -> {:error, "ARTIFACT_UPLOAD_FAILED"}
              end
          end
        rescue
          _ -> {:error, "ARTIFACT_UPLOAD_FAILED"}
        end
      end

      store_json = fn value, filename ->
        with {:ok, bytes} <- Jason.encode(value),
             {:ok, stored} <- store_bytes.(bytes, "application/json", filename) do
          {:ok, stored}
        else
          _ -> {:error, "ARTIFACT_JSON_STORE_FAILED"}
        end
      end

      merge_attachment_maps = fn maps ->
        Enum.reduce(maps, %{}, fn map, acc ->
          if is_map(map), do: Map.merge(acc, map), else: acc
        end)
      end

      first_key = fn map ->
        if is_map(map) and map_size(map) > 0,
          do: map |> Map.keys() |> List.first() |> to_string(),
          else: nil
      end

      publish_to_application = fn application_id, files ->
        try do
          app = Dash.Applications.get_application!(application_id)
          existing = attachment_map.(app)
          merged = Map.merge(existing, files)

          if merged == existing do
            :ok
          else
            case Dash.Repo.update(Ecto.Changeset.change(app, %{attachments: merged})) do
              {:ok, _} -> :ok
              _ -> {:error, "APPLICATION_ATTACHMENT_PUBLISH_FAILED"}
            end
          end
        rescue
          _ -> {:error, "APPLICATION_ATTACHMENT_PUBLISH_FAILED"}
        end
      end

      parse_range = fn filename ->
        case Regex.run(~r/(?:pages[-_])?(\d+)[-_](\d+)\.pdf\z/i, to_string(filename || "")) do
          [_, first, last] ->
            with {from, ""} <- Integer.parse(first),
                 {to, ""} <- Integer.parse(last),
                 true <- from > 0 and to >= from do
              {:ok, from, to}
            else
              _ -> :error
            end

          _ ->
            :error
        end
      end

      normalize_ids = fn inputs ->
        raw =
          Map.get(inputs, "cam_attachment_ids") ||
            Map.get(inputs, :cam_attachment_ids) ||
            Map.get(inputs, "cam_attachment_id") ||
            Map.get(inputs, :cam_attachment_id) ||
            []

        raw = if is_list(raw), do: raw, else: [raw]

        raw
        |> Enum.map(&to_string/1)
        |> Enum.reject(&(String.trim(&1) == ""))
        |> Enum.uniq()
      end

      intake_step = [
        "e2m_intake_0",
        "E2m CAM Intake",
        [[]],
        fn inputs, step_results, _message, ctx ->
          prior = Map.get(step_results, "e2m_intake_0") || %{}

          if Map.get(prior, "status") == "completed" do
            {:ok, prior}
          else
            application_id =
              Map.get(inputs, "application_id") ||
                Map.get(inputs, :application_id) ||
                Map.get(ctx.application || %{}, :id) ||
                Map.get(ctx.application || %{}, "id")

            ids = normalize_ids.(inputs)

            failure =
              cond do
                not Dash.Integrations.Sarvam.Client.api_key_configured?() ->
                  "SARVAM_CREDENTIALS_MISSING"

                match?({:error, _}, schema_result) ->
                  "E2M_SCHEMA_INVALID"

                application_id in [nil, ""] ->
                  "APPLICATION_ID_MISSING"

                ids == [] ->
                  "CAM_ATTACHMENT_IDS_MISSING"

                length(ids) != 1 ->
                  "E2M_REQUIRES_ONE_UNSPLIT_CAM_PDF"

                true ->
                  nil
              end

            if failure do
              result = %{
                "status" => "failed",
                "failure_type" => failure,
                "application_id" => safe_string.(application_id),
                "render_component" => render.("E2m Intake Failed", [["Reason", failure]])
              }

              {:failed, result}
            else
              with {:ok, app} <- load_application.(application_id) do
                resolved =
                  Enum.reduce_while(ids, {:ok, []}, fn id, {:ok, acc} ->
                    case resolve_attachment.(app, id) do
                      {:ok, key, info} ->
                        filename = file_field.(info, "client_name") || "#{id}.pdf"

                        content_type =
                          String.downcase(to_string(file_field.(info, "content_type") || ""))

                        pdf? =
                          String.contains?(content_type, "pdf") or
                            String.ends_with?(String.downcase(filename), ".pdf")

                        if pdf? do
                          {page_from, page_to} =
                            case parse_range.(filename) do
                              {:ok, from, to} -> {from, to}
                              :error -> {nil, nil}
                            end

                          page_count =
                            if is_integer(page_from) and is_integer(page_to),
                              do: page_to - page_from + 1,
                              else: nil

                          part = %{
                            "sequence" => length(acc) + 1,
                            "attachment_id" => key,
                            "filename" => filename,
                            "page_from" => page_from,
                            "page_to" => page_to,
                            "page_count_from_filename" => page_count,
                            "descriptor" => info
                          }

                          {:cont, {:ok, acc ++ [part]}}
                        else
                          {:halt, {:error, "CAM_ATTACHMENT_NOT_PDF: #{filename}"}}
                        end

                      {:error, reason} ->
                        {:halt, {:error, "#{reason}: #{id}"}}
                    end
                  end)

                case resolved do
                  {:error, reason} ->
                    {:failed,
                     %{
                       "status" => "failed",
                       "failure_type" => reason,
                       "application_id" => to_string(application_id),
                       "render_component" => render.("E2m Intake Failed", [["Reason", reason]])
                     }}

                  {:ok, parts} ->
                    ordered =
                      if length(parts) == 1 do
                        parts
                      else
                        if Enum.all?(parts, &is_integer(&1["page_from"])) do
                          Enum.sort_by(parts, & &1["page_from"])
                        else
                          parts
                        end
                      end

                    continuity_ok? =
                      ordered
                      |> Enum.chunk_every(2, 1, :discard)
                      |> Enum.all?(fn [left, right] ->
                        is_integer(left["page_to"]) and is_integer(right["page_from"]) and
                          right["page_from"] == left["page_to"] + 1
                      end)

                    if length(ordered) > 1 and not continuity_ok? do
                      reason = "CAM_PART_ORDER_AMBIGUOUS_OR_NON_CONTIGUOUS"

                      {:failed,
                       %{
                         "status" => "failed",
                         "failure_type" => reason,
                         "application_id" => to_string(application_id),
                         "render_component" => render.("E2m Intake Failed", [["Reason", reason]])
                       }}
                    else
                      sanitized =
                        Enum.with_index(ordered, 1)
                        |> Enum.map(fn {part, sequence} ->
                          part
                          |> Map.put("sequence", sequence)
                          |> Map.drop(["descriptor"])
                        end)

                      {:ok,
                       %{
                         "status" => "completed",
                         "application_id" => to_string(application_id),
                         "parts" => sanitized,
                         "part_count" => length(sanitized),
                         "schema_profile" => schema_profile,
                         "workflow_version" => version,
                         "render_component" =>
                           render.("E2m CAM Ready", [
                             ["Parts", to_string(length(sanitized))],
                             ["Files", sanitized |> Enum.map(& &1["filename"]) |> Enum.join(", ")]
                           ])
                       }}
                    end
                end
              else
                {:error, reason} ->
                  {:failed,
                   %{
                     "status" => "failed",
                     "failure_type" => reason,
                     "render_component" => render.("E2m Intake Failed", [["Reason", reason]])
                   }}
              end
            end
          end
        end
      ]

      split_step = [
        "e2m_split_0",
        "Split CAM into 10-page Chunks",
        [
          ["e2m_intake_0"],
          fn _inputs, results, _ctx ->
            get_in(results, ["e2m_intake_0", "status"]) == "completed"
          end
        ],
        fn _inputs, results, message, ctx ->
          prior = Map.get(results, "e2m_split_0") || %{}

          if Map.get(prior, "status") == "completed" and
               is_list(Map.get(prior, "chunks")) do
            {:ok, prior}
          else
            if Map.get(prior, "status") == "prepared" and not is_nil(message) do
              {:ok, Map.put(prior, "status", "completed")}
            else
              intake = Map.get(results, "e2m_intake_0") || %{}
              [source | _] = Map.get(intake, "parts") || []

              with true <- is_map(source),
                   {:ok, app} <- load_application.(Map.get(intake, "application_id")),
                   {:ok, key, descriptor} <-
                     resolve_attachment.(app, Map.get(source, "attachment_id")),
                   {:ok, pdf_bytes} <- fetch_attachment.(key, descriptor),
                   {:ok, split} <-
                     Dash.Integrations.Sarvam.DocumentAI.PDFChunks.split(
                       pdf_bytes,
                       Map.get(source, "filename") || "cam.pdf",
                       max_pages: 10
                     ),
                   true <- length(Map.get(split, :chunks)) <= chunk_slot_limit do
                stored =
                  Enum.reduce_while(Map.get(split, :chunks), {:ok, [], []}, fn chunk,
                                                                               {:ok, chunks, maps} ->
                    case store_bytes.(chunk.bytes, "application/pdf", chunk.filename) do
                      {:ok, attachment_map} ->
                        durable_chunk = %{
                          "index" => chunk.index,
                          "first_page" => chunk.first_page,
                          "last_page" => chunk.last_page,
                          "page_count" => chunk.page_count,
                          "filename" => chunk.filename,
                          "attachment_key" => first_key.(attachment_map),
                          "attachment_map" => attachment_map
                        }

                        {:cont, {:ok, chunks ++ [durable_chunk], maps ++ [attachment_map]}}

                      {:error, reason} ->
                        {:halt, {:error, reason}}
                    end
                  end)

                case stored do
                  {:ok, chunks, maps} ->
                    attachments = merge_attachment_maps.(maps)

                    result = %{
                      "status" => "prepared",
                      "source_filename" => Map.get(source, "filename"),
                      "page_count" => Map.get(split, :page_count),
                      "chunk_count" => length(chunks),
                      "chunks" => chunks,
                      "max_pages_per_chunk" => 10,
                      "render_component" =>
                        render.("CAM Split Complete", [
                          ["Pages", to_string(Map.get(split, :page_count))],
                          ["Chunks", to_string(length(chunks))],
                          ["Maximum pages per chunk", "10"]
                        ])
                    }

                    {:ok, _message} = schedule.(ctx, "e2m_split_0")
                    {:waiting, "message", result, %{add: attachments}}

                  {:error, reason} ->
                    {:error, %{"status" => "failed", "failure_type" => reason}}
                end
              else
                false ->
                  {:error,
                   %{
                     "status" => "failed",
                     "failure_type" => "CAM_CHUNK_COUNT_EXCEEDS_#{chunk_slot_limit}"
                   }}

                {:error, reason} ->
                  {:error, %{"status" => "failed", "failure_type" => safe_string.(reason)}}

                _ ->
                  {:error, %{"status" => "failed", "failure_type" => "CAM_SPLIT_FAILED"}}
              end
            end
          end
        end
      ]

      submit_steps =
        if prepared_chunk_count > 0 do
          Enum.map(1..prepared_chunk_count, fn sequence ->
            step_id = "e2m_submit_#{sequence}"

            [
              step_id,
              "Submit E2m Extract Part #{sequence}",
              [
                ["e2m_split_0"],
                fn _inputs, results, _ctx ->
                  get_in(results, ["e2m_split_0", "status"]) == "completed" and
                    (get_in(results, ["e2m_split_0", "chunk_count"]) || 0) >= sequence
                end
              ],
              fn _inputs, results, _message, _ctx ->
                prior = Map.get(results, step_id) || %{}

                if Map.get(prior, "status") == "submitted" and
                     nonblank?.(Map.get(prior, "job_id")) do
                  {:ok, prior}
                else
                  split = Map.get(results, "e2m_split_0") || %{}
                  part = Enum.at(Map.get(split, "chunks") || [], sequence - 1)

                  with true <- is_map(part),
                       attachment_map when is_map(attachment_map) <-
                         Map.get(part, "attachment_map"),
                       [url | _] <-
                         attachment_map
                         |> file_utils.get_file_urls_with_file_name()
                         |> extract_urls.(),
                       {:ok, %Finch.Response{status: status, body: pdf_bytes}}
                       when status in 200..299 and is_binary(pdf_bytes) <-
                         Finch.build(:get, url, [])
                         |> Finch.request(Dash.Finch, receive_timeout: timeout_ms),
                       {:ok, schema, schema_bytes} <- schema_result do
                    case Dash.Integrations.Sarvam.DocumentAI.Extract.create_job(
                           pdf_bytes,
                           Map.get(part, "filename"),
                           schema,
                           receive_timeout: timeout_ms
                         ) do
                      {:ok, decoded} ->
                        job_id = Map.get(decoded, "job_id")

                        if nonblank?.(job_id) do
                          {:ok,
                           %{
                             "status" => "submitted",
                             "job_id" => job_id,
                             "sequence" => sequence,
                             "filename" => Map.get(part, "filename"),
                             "page_from" => Map.get(part, "first_page"),
                             "page_to" => Map.get(part, "last_page"),
                             "schema_sha256" =>
                               :crypto.hash(:sha256, schema_bytes)
                               |> Base.encode16(case: :lower),
                             "render_component" =>
                               render.("E2m Extract Submitted", [
                                 ["Part", to_string(sequence)],
                                 ["Job ID", job_id]
                               ])
                           }}
                        else
                          {:error,
                           %{
                             "status" => "failed",
                             "failure_type" => "EXTRACT_JOB_ID_MISSING",
                             "sequence" => sequence
                           }}
                        end

                      {:error, error} ->
                        {:error,
                         %{
                           "status" => "failed",
                           "failure_type" => "EXTRACT_SUBMIT_FAILED",
                           "provider_error" => error,
                           "sequence" => sequence
                         }}
                    end
                  else
                    {:error, reason} ->
                      {:error,
                       %{"status" => "failed", "failure_type" => reason, "sequence" => sequence}}

                    _ ->
                      {:error,
                       %{
                         "status" => "failed",
                         "failure_type" => "EXTRACT_INPUT_INVALID",
                         "sequence" => sequence
                       }}
                  end
                end
              end
            ]
          end)
        else
          []
        end

      poll_steps =
        if prepared_chunk_count > 0 do
          Enum.map(1..prepared_chunk_count, fn sequence ->
            submit_id = "e2m_submit_#{sequence}"
            step_id = "e2m_poll_#{sequence}"

            [
              step_id,
              "Poll E2m Extract Part #{sequence}",
              [
                [submit_id],
                fn _inputs, results, _ctx ->
                  get_in(results, [submit_id, "status"]) == "submitted"
                end
              ],
              fn _inputs, results, message, ctx ->
                prior = Map.get(results, step_id) || %{}
                submit = Map.get(results, submit_id) || %{}
                job_id = Map.get(submit, "job_id")
                attempts = Map.get(prior, "poll_attempts") || 0

                if Map.get(prior, "status") == "completed" do
                  {:ok, prior}
                else
                  case Dash.Integrations.Sarvam.DocumentAI.Extract.status(
                         job_id,
                         receive_timeout: timeout_ms
                       ) do
                    {:ok, decoded} ->
                      provider_status =
                        Dash.Integrations.Sarvam.DocumentAI.Extract.normalized_status(decoded)

                      cond do
                        provider_status in ["completed", "partially_completed"] ->
                          {:ok,
                           %{
                             "status" => "completed",
                             "provider_status" => provider_status,
                             "job_id" => job_id,
                             "poll_attempts" => attempts + 1,
                             "sequence" => sequence,
                             "render_component" =>
                               render.("E2m Extract Completed", [
                                 ["Part", to_string(sequence)],
                                 ["Status", provider_status]
                               ])
                           }}

                        provider_status in ["failed", "rejected", "cancelled"] ->
                          {:error,
                           %{
                             "status" => "failed",
                             "failure_type" => "EXTRACT_JOB_#{String.upcase(provider_status)}",
                             "provider_status" => provider_status,
                             "job_id" => job_id,
                             "sequence" => sequence
                           }}

                        attempts + 1 >= poll_limit ->
                          {:error,
                           %{
                             "status" => "failed",
                             "failure_type" => "EXTRACT_POLL_LIMIT_REACHED",
                             "job_id" => job_id,
                             "poll_attempts" => attempts + 1,
                             "sequence" => sequence
                           }}

                        true ->
                          {:ok, _message} = schedule.(ctx, step_id)

                          {:waiting, "message",
                           %{
                             "status" => "polling",
                             "provider_status" => provider_status,
                             "job_id" => job_id,
                             "poll_attempts" => attempts + 1,
                             "sequence" => sequence,
                             "last_wakeup_received" => not is_nil(message)
                           }}
                      end

                    {:error, error} ->
                      {:error,
                       %{
                         "status" => "failed",
                         "failure_type" => "EXTRACT_STATUS_FAILED",
                         "provider_error" => error,
                         "job_id" => job_id,
                         "sequence" => sequence
                       }}
                  end
                end
              end
            ]
          end)
        else
          []
        end

      result_steps =
        if prepared_chunk_count > 0 do
          Enum.map(1..prepared_chunk_count, fn sequence ->
            submit_id = "e2m_submit_#{sequence}"
            poll_id = "e2m_poll_#{sequence}"
            step_id = "e2m_result_#{sequence}"

            [
              step_id,
              "Download E2m Result Part #{sequence}",
              [
                [poll_id],
                fn _inputs, results, _ctx ->
                  get_in(results, [poll_id, "status"]) == "completed"
                end
              ],
              fn _inputs, results, _message, _ctx ->
                prior = Map.get(results, step_id) || %{}

                if Map.get(prior, "status") == "completed" and is_map(Map.get(prior, "result")) do
                  {:ok, prior}
                else
                  submit = Map.get(results, submit_id) || %{}
                  job_id = Map.get(submit, "job_id")

                  case Dash.Integrations.Sarvam.DocumentAI.Extract.results(
                         job_id,
                         receive_timeout: timeout_ms
                       ) do
                    {:ok, decoded} ->
                      result = Map.get(decoded, "result")

                      if is_map(result) do
                        {:ok,
                         %{
                           "status" => "completed",
                           "sequence" => sequence,
                           "job_id" => job_id,
                           "result" => result,
                           "annotations" => Map.get(decoded, "annotations") || %{},
                           "render_component" =>
                             render.("E2m Result Ready", [
                               ["Part", to_string(sequence)],
                               ["Job ID", job_id]
                             ])
                         }}
                      else
                        {:error,
                         %{
                           "status" => "failed",
                           "failure_type" => "EXTRACT_RESULT_SHAPE_INVALID",
                           "sequence" => sequence,
                           "job_id" => job_id
                         }}
                      end

                    {:error, error} ->
                      {:error,
                       %{
                         "status" => "failed",
                         "failure_type" => "EXTRACT_RESULT_FAILED",
                         "provider_error" => error,
                         "sequence" => sequence,
                         "job_id" => job_id
                       }}
                  end
                end
              end
            ]
          end)
        else
          []
        end

      result_ids =
        if prepared_chunk_count > 0,
          do: Enum.map(1..prepared_chunk_count, &"e2m_result_#{&1}"),
          else: []

      merge_step = [
        "e2m_merge_0",
        "Merge E2m Extraction",
        [
          ["e2m_split_0"],
          fn _inputs, results, _ctx ->
            chunk_count = get_in(results, ["e2m_split_0", "chunk_count"]) || 0

            chunk_count > 0 and
              Enum.all?(1..chunk_count, fn sequence ->
                get_in(results, ["e2m_result_#{sequence}", "status"]) == "completed"
              end)
          end
        ],
        fn _inputs, results, _message, _ctx ->
          prior = Map.get(results, "e2m_merge_0") || %{}

          if Map.get(prior, "status") in ["completed", "completed_with_warnings"] and
               nonblank?.(Map.get(prior, "extraction_attachment_key")) do
            {:ok, prior}
          else
            intake = Map.get(results, "e2m_intake_0") || %{}
            split = Map.get(results, "e2m_split_0") || %{}
            parts = Map.get(split, "chunks") || []
            chunk_count = Map.get(split, "chunk_count") || 0

            runs =
              Enum.map(1..chunk_count, fn sequence ->
                submit = Map.get(results, "e2m_submit_#{sequence}") || %{}
                downloaded = Map.get(results, "e2m_result_#{sequence}") || %{}
                part = Enum.at(parts, sequence - 1) || %{}
                first_page = Map.get(part, "first_page")

                %{
                  "profile" => "position_aware",
                  "chunk" => %{
                    "index" => sequence,
                    "first_page" => first_page,
                    "last_page" => Map.get(part, "last_page"),
                    "source_filename" => Map.get(part, "filename")
                  },
                  "job_id" => Map.get(submit, "job_id"),
                  "result" => Map.get(downloaded, "result") || %{},
                  "annotations" => Map.get(downloaded, "annotations") || %{}
                }
              end)

            merge_module = Dash.DeploymentConfig.CamE2mMergeV2

            compile_result =
              if Code.ensure_loaded?(merge_module) do
                :ok
              else
                with {:ok, compressed} <- Base.decode64(merge_source_gzip_b64),
                     source when is_binary(source) <- :zlib.gunzip(compressed) do
                  deployment_source =
                    source
                    |> String.replace(
                      "Dash.Scripts.CamPipeline.DocAiExtract.Merge",
                      "Dash.DeploymentConfig.CamE2mMergeV2"
                    )
                    |> String.replace(
                      "a != [] and b != [] and\n      (MapSet.subset?(MapSet.new(a), MapSet.new(b)) or\n         MapSet.subset?(MapSet.new(b), MapSet.new(a)))",
                      "a != [] and b != [] and List.first(a) == List.first(b) and\n      MapSet.size(MapSet.intersection(MapSet.new(a), MapSet.new(b))) >= min(2, min(length(a), length(b)))"
                    )

                  try do
                    Code.compile_string(deployment_source, "cam_e2m_merge_embedded.ex")
                    :ok
                  rescue
                    error -> {:error, Exception.message(error)}
                  end
                else
                  _ -> {:error, "embedded_merge_asset_invalid"}
                end
              end

            case compile_result do
              {:error, reason} ->
                {:error,
                 %{
                   "status" => "failed",
                   "failure_type" => "E2M_MERGE_COMPILE_FAILED",
                   "reason" => reason
                 }}

              :ok ->
                try do
                  {extraction, raw} = merge_module.merge(runs, min_confidence: 0.0)

                  first_scalar = fn field ->
                    runs
                    |> Enum.sort_by(&get_in(&1, ["chunk", "index"]))
                    |> Enum.find_value(fn run ->
                      value = get_in(run, ["result", field])
                      if value not in [nil, ""], do: value
                    end)
                  end

                  tenure = first_scalar.("tenure_months")
                  base_loan = first_scalar.("base_loan_amount")
                  life_sum = first_scalar.("life_sum_assured")
                  life_term = first_scalar.("life_coverage_term_years")
                  life_ex_tax = first_scalar.("life_premium_before_tax")
                  life_gst = first_scalar.("life_gst")
                  life_total = first_scalar.("life_premium_total")
                  general_sum = first_scalar.("general_sum_insured")
                  general_term = first_scalar.("general_policy_term_years")
                  general_total = first_scalar.("general_premium_total")
                  insurance_total = first_scalar.("total_insurance")

                  loan_plus_insurance =
                    if is_number(base_loan) and is_number(insurance_total),
                      do: base_loan + insurance_total,
                      else: first_scalar.("loan_plus_insurance")

                  extraction =
                    extraction
                    |> put_in(["sanction_details", "tenure"], tenure)
                    |> put_in(["sanction_details", "tenure_type"], "Months")
                    |> put_in(["insurance", "base_loan"], base_loan)
                    |> put_in(["insurance", "life", "sum_assured"], life_sum)
                    |> put_in(["insurance", "life", "coverage_term_years"], life_term)
                    |> put_in(["insurance", "life", "premium_ex_tax"], life_ex_tax)
                    |> put_in(["insurance", "life", "gst"], life_gst)
                    |> put_in(["insurance", "life", "premium_total"], life_total)
                    |> put_in(["insurance", "life_total"], life_total)
                    |> put_in(["insurance", "general", "sum_insured"], general_sum)
                    |> put_in(["insurance", "general", "policy_term_years"], general_term)
                    |> put_in(["insurance", "general", "premium_total"], general_total)
                    |> put_in(["insurance", "general_total"], general_total)
                    |> put_in(["insurance", "total"], insurance_total)
                    |> put_in(["insurance", "loan_plus_insurance"], loan_plus_insurance)

                  ledger = merge_module.candidate_ledger(runs)

                  annotations =
                    Map.new(runs, fn run ->
                      chunk = Map.get(run, "chunk") || %{}

                      key =
                        "#{Map.get(chunk, "first_page") || "?"}-" <>
                          "#{Map.get(chunk, "last_page") || "?"}:position_aware"

                      {key, Map.get(run, "annotations") || %{}}
                    end)

                  schema_sha =
                    case schema_result do
                      {:ok, _schema, bytes} ->
                        :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

                      _ ->
                        nil
                    end

                  manifest = %{
                    "workflow_version" => version,
                    "pipeline_variant" => "E2m",
                    "schema_profile" => schema_profile,
                    "schema_sha256" => schema_sha,
                    "application_id" => Map.get(intake, "application_id"),
                    "source_page_count" => Map.get(split, "page_count"),
                    "part_count" => chunk_count,
                    "parts" =>
                      Enum.map(runs, fn run ->
                        %{
                          "job_id" => Map.get(run, "job_id"),
                          "chunk" => Map.get(run, "chunk")
                        }
                      end),
                    "artifact_names" => [
                      "cam_e2m_extraction.json",
                      "cam_e2m_raw_merged.json",
                      "cam_e2m_annotations.json",
                      "cam_e2m_candidate_ledger.json",
                      "cam_e2m_manifest.json"
                    ]
                  }

                  with {:ok, extraction_map} <-
                         store_json.(extraction, "cam_e2m_extraction.json"),
                       {:ok, raw_map} <-
                         store_json.(raw, "cam_e2m_raw_merged.json"),
                       {:ok, annotation_map} <-
                         store_json.(annotations, "cam_e2m_annotations.json"),
                       {:ok, ledger_map} <-
                         store_json.(ledger, "cam_e2m_candidate_ledger.json"),
                       {:ok, manifest_map} <-
                         store_json.(manifest, "cam_e2m_manifest.json") do
                    all_maps =
                      merge_attachment_maps.([
                        extraction_map,
                        raw_map,
                        annotation_map,
                        ledger_map,
                        manifest_map
                      ])

                    publish_status =
                      publish_to_application.(Map.get(intake, "application_id"), all_maps)

                    warnings =
                      (Map.get(extraction, "review_issues") || []) ++
                        if(publish_status == :ok,
                          do: [],
                          else: ["APPLICATION_ATTACHMENT_PUBLISH_FAILED"]
                        )

                    status = if warnings == [], do: "completed", else: "completed_with_warnings"

                    result = %{
                      "status" => status,
                      "pipeline_variant" => "E2m",
                      "schema_version" => Map.get(extraction, "schema_version"),
                      "application_id" => Map.get(intake, "application_id"),
                      "applicant_count" => length(Map.get(extraction, "applicants") || []),
                      "review_issue_count" => length(warnings),
                      "review_issues" => warnings,
                      "extraction_attachment_key" => first_key.(extraction_map),
                      "manifest_attachment_key" => first_key.(manifest_map),
                      "application_publish_status" =>
                        if(publish_status == :ok, do: "completed", else: "failed"),
                      "render_component" =>
                        render.("E2m CAM Extraction", [
                          ["Status", status],
                          [
                            "Applicants",
                            to_string(length(Map.get(extraction, "applicants") || []))
                          ],
                          ["Review issues", to_string(length(warnings))],
                          ["Canonical artifact", first_key.(extraction_map) || "—"]
                        ])
                    }

                    {:ok, result, %{add: all_maps}}
                  else
                    {:error, reason} ->
                      {:error,
                       %{
                         "status" => "failed",
                         "failure_type" => reason
                       }}
                  end
                rescue
                  error ->
                    {:error,
                     %{
                       "status" => "failed",
                       "failure_type" => "E2M_MERGE_FAILED",
                       "reason" => Exception.message(error)
                     }}
                end
            end
          end
        end
      ]

      persist_step = [
        "e2m_persist_0",
        "Persist E2m Extraction to Dash",
        [
          ["e2m_merge_0"],
          fn _inputs, results, _ctx ->
            get_in(results, ["e2m_merge_0", "status"]) in [
              "completed",
              "completed_with_warnings"
            ]
          end
        ],
        fn _inputs, results, _message, ctx ->
          merged = Map.get(results, "e2m_merge_0") || %{}
          prior = Map.get(results, "e2m_persist_0") || %{}
          application_id = Map.get(merged, "application_id")
          source_key = Map.get(merged, "extraction_attachment_key")

          nonblank = fn
            nil -> false
            value when is_binary(value) -> String.trim(value) != ""
            _ -> true
          end

          compact_attrs = fn attrs ->
            Map.new(attrs, fn {key, value} -> {to_string(key), value} end)
            |> Enum.reject(fn {_key, value} -> not nonblank.(value) end)
            |> Map.new()
          end

          normalized_name = fn value ->
            value
            |> to_string()
            |> String.trim()
            |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
            |> String.replace(~r/\s+/, " ")
            |> String.upcase()
          end

          parse_date = fn
            value when is_binary(value) ->
              case Date.from_iso8601(String.trim(value)) do
                {:ok, date} -> date
                _ -> nil
              end

            %Date{} = date ->
              date

            _ ->
              nil
          end

          money = fn
            value when is_integer(value) or is_float(value) ->
              %Money{amount: trunc(value * 100), currency: :INR}

            _ ->
              nil
          end

          scalar = fn
            %{"normalized" => value} when value not in [nil, ""] -> value
            %{"raw" => value} -> value
            value -> value
          end

          exact_option = fn value, options ->
            value = scalar.(value)

            if nonblank.(value) do
              needle = String.downcase(String.trim(to_string(value)))
              Enum.find(options, &(String.downcase(&1) == needle))
            end
          end

          error_text = fn
            %Ecto.Changeset{} = changeset ->
              changeset.errors
              |> Enum.map(fn {field, {message, _opts}} -> "#{field} #{message}" end)
              |> Enum.join(", ")

            reason ->
              inspect(reason, limit: 20, printable_limit: 1_000)
          end

          save_one = fn entity, existing, attrs ->
            attrs = compact_attrs.(attrs)

            result =
              if is_nil(existing) do
                Dash.Automation.ExecutorUtils.create(ctx, entity, attrs, %{}, nil)
              else
                changes =
                  Enum.reduce(attrs, %{}, fn {field, proposed}, acc ->
                    current = Map.get(existing, String.to_existing_atom(field))
                    if nonblank.(current), do: acc, else: Map.put(acc, field, proposed)
                  end)

                if map_size(changes) == 0 do
                  {:noop, existing}
                else
                  Dash.Automation.ExecutorUtils.update(
                    ctx,
                    entity,
                    existing,
                    changes,
                    %{},
                    nil
                  )
                end
              end

            case result do
              {:ok, record} ->
                {:ok, record, if(is_nil(existing), do: "created", else: "updated")}

              {:noop, record} ->
                {:ok, record, "unchanged"}

              record when is_struct(record) ->
                {:ok, record, if(is_nil(existing), do: "created", else: "updated")}

              {:error, reason} ->
                {:error, "#{entity}: #{error_text.(reason)}"}

              other ->
                {:error, "#{entity}: unexpected result #{error_text.(other)}"}
            end
          end

          save_exact = fn entity, existing, attrs ->
            attrs = compact_attrs.(attrs)

            if is_nil(existing) do
              save_one.(entity, existing, attrs)
            else
              changes =
                Enum.reduce(attrs, %{}, fn {field, proposed}, acc ->
                  current = Map.get(existing, String.to_existing_atom(field))
                  if current == proposed, do: acc, else: Map.put(acc, field, proposed)
                end)

              if map_size(changes) == 0 do
                {:ok, existing, "unchanged"}
              else
                case Dash.Automation.ExecutorUtils.update(
                       ctx,
                       entity,
                       existing,
                       changes,
                       %{},
                       nil
                     ) do
                  {:ok, record} -> {:ok, record, "updated"}
                  record when is_struct(record) -> {:ok, record, "updated"}
                  {:error, reason} -> {:error, "#{entity}: #{error_text.(reason)}"}
                  other -> {:error, "#{entity}: unexpected result #{error_text.(other)}"}
                end
              end
            end
          end

          load_extraction = fn ->
            case Map.get(merged, "extraction") do
              extraction when is_map(extraction) ->
                {:ok, extraction}

              _ ->
                with true <- nonblank.(application_id),
                     true <- nonblank.(source_key),
                     app <- Dash.Applications.get_application!(application_id),
                     descriptor when is_map(descriptor) <-
                       Map.get(app.attachments || %{}, source_key),
                     body when is_binary(body) <-
                       S3Writer.get_script(descriptor["s3_path"], descriptor["iv"]),
                     {:ok, extraction} when is_map(extraction) <- Jason.decode(body) do
                  {:ok, extraction}
                else
                  _ -> {:error, "E2M_EXTRACTION_LOAD_FAILED"}
                end
            end
          end

          add_operation = fn acc, entity, action ->
            Map.update!(acc, "operations", &(&1 ++ [%{"entity" => entity, "action" => action}]))
          end

          fail = fn reason, acc ->
            {:error,
             %{
               "status" => "failed",
               "failure_type" => "E2M_SCHEMA_PERSIST_FAILED",
               "reason" => reason,
               "source_attachment_key" => source_key,
               "operation_count" => length(acc["operations"] || []),
               "operations" => acc["operations"] || [],
               "render_component" =>
                 render.("E2m Schema Persistence Failed", [
                   ["Reason", reason],
                   ["Completed operations", to_string(length(acc["operations"] || []))]
                 ])
             }}
          end

          persist_supplemental = fn extraction, acc ->
            applicants = Map.get(extraction, "applicants") || []
            income_rows = get_in(extraction, ["income", "applicants"]) || []
            residence = Map.get(extraction, "residence") || %{}
            expenses = get_in(extraction, ["expenses", "monthly"]) || %{}
            verifications = Map.get(extraction, "verifications") || %{}

            primary_index =
              Enum.find_index(applicants, &(Map.get(&1, "applicant_type") == "Applicant")) || 0

            earning_members =
              income_rows
              |> Enum.count(fn row ->
                value = row["net_monthly_salary"] || row["appraised_gross_monthly"]
                is_number(value) and value > 0
              end)

            Enum.with_index(applicants)
            |> Enum.reduce_while({:ok, acc}, fn {applicant, index}, {:ok, sacc} ->
              app = Dash.ProductApplications.get_application_details!(application_id)

              sp =
                Enum.find(app.sole_proprietorships || [], fn row ->
                  normalized_name.(row.name) == normalized_name.(applicant["name"])
                end)

              if is_nil(sp) do
                {:halt, {:error, "supplemental applicant not found: #{applicant["name"]}", sacc}}
              else
                sp =
                  Dash.Repo.preload(
                    sp,
                    [
                      :sole_proprietorship_family_info,
                      :sole_proprietorship_verification_details,
                      sole_proprietorship_financial_info: [
                        :sole_proprietorship_salary,
                        sole_proprietorship_other_income_and_expenses: [
                          :sole_proprietorship_personal_expenses
                        ]
                      ]
                    ],
                    force: true
                  )

                primary? = index == primary_index

                family_result =
                  if primary? and
                       Enum.any?(
                         ["family_member_count", "ownership", "monthly_rent"],
                         &nonblank.(residence[&1])
                       ) do
                    member_count = residence["family_member_count"]

                    save_one.(
                      "sole_proprietorship_family_info",
                      sp.sole_proprietorship_family_info,
                      %{
                        "sole_proprietorship_id" => sp.id,
                        "no_members" => member_count,
                        "no_earning_members" => earning_members,
                        "no_of_dependents" =>
                          if(is_integer(member_count),
                            do: max(member_count - earning_members, 0),
                            else: nil
                          ),
                        "accomodation_type" =>
                          exact_option.(residence["ownership"], [
                            "Rented",
                            "Leased",
                            "Owned",
                            "Shared Accomodation"
                          ]),
                        "rent_per_month" => money.(residence["monthly_rent"])
                      }
                    )
                  else
                    {:ok, nil, nil}
                  end

                case family_result do
                  {:error, reason} ->
                    {:halt, {:error, reason, sacc}}

                  {:ok, _family, family_action} ->
                    sacc =
                      if family_action,
                        do:
                          add_operation.(sacc, "sole_proprietorship_family_info", family_action),
                        else: sacc

                    verification_result =
                      if primary? do
                        Enum.reduce_while(verifications, {:ok, sacc}, fn {kind, verification},
                                                                         {:ok, vacc} ->
                          place =
                            case kind do
                              "business" -> "Office"
                              "property" -> "Property"
                              "residence" -> "Residence"
                              _ -> nil
                            end

                          date = parse_date.(verification["date"])

                          existing =
                            Enum.find(sp.sole_proprietorship_verification_details || [], fn row ->
                              row.place_of_verification == place and row.verification_on == date
                            end)

                          case save_one.("sole_proprietorship_verification_detail", existing, %{
                                 "sole_proprietorship_id" => sp.id,
                                 "place_of_verification" => place,
                                 "verification_on" => date,
                                 "verification_comments" => verification["address"]
                               }) do
                            {:ok, _record, action} ->
                              {:cont,
                               {:ok,
                                add_operation.(
                                  vacc,
                                  "sole_proprietorship_verification_detail",
                                  action
                                )}}

                            {:error, reason} ->
                              {:halt, {:error, reason, vacc}}
                          end
                        end)
                      else
                        {:ok, sacc}
                      end

                    case verification_result do
                      {:error, reason, vacc} ->
                        {:halt, {:error, reason, vacc}}

                      {:ok, sacc} ->
                        income = Enum.at(income_rows, index) || %{}

                        has_income =
                          Enum.any?(
                            ["net_monthly_salary", "appraised_gross_monthly"],
                            &nonblank.(income[&1])
                          )

                        has_expenses =
                          primary? and Enum.any?(Map.values(expenses), &nonblank.(&1))

                        if has_income or has_expenses do
                          case save_one.(
                                 "sole_proprietorship_financial_info",
                                 sp.sole_proprietorship_financial_info,
                                 %{"sole_proprietorship_id" => sp.id}
                               ) do
                            {:error, reason} ->
                              {:halt, {:error, reason, sacc}}

                            {:ok, financial, financial_action} ->
                              sacc =
                                add_operation.(
                                  sacc,
                                  "sole_proprietorship_financial_info",
                                  financial_action
                                )

                              financial =
                                Dash.Repo.preload(
                                  financial,
                                  [
                                    :sole_proprietorship_salary,
                                    sole_proprietorship_other_income_and_expenses: [
                                      :sole_proprietorship_personal_expenses
                                    ]
                                  ],
                                  force: true
                                )

                              salary_result =
                                if has_income do
                                  existing_salary =
                                    Enum.find(
                                      financial.sole_proprietorship_salary || [],
                                      &is_nil(&1.salary_credit_date)
                                    )

                                  save_one.("sole_proprietorship_salary", existing_salary, %{
                                    "sole_proprietorship_financial_info_id" => financial.id,
                                    "net_salary" =>
                                      money.(
                                        income["net_monthly_salary"] ||
                                          income["average_monthly_net_salary"]
                                      ),
                                    "gross_fixed_salary" =>
                                      money.(income["appraised_gross_monthly"]),
                                    "credited_to_bank" => true
                                  })
                                else
                                  {:ok, nil, nil}
                                end

                              case salary_result do
                                {:error, reason} ->
                                  {:halt, {:error, reason, sacc}}

                                {:ok, _salary, salary_action} ->
                                  sacc =
                                    if salary_action,
                                      do:
                                        add_operation.(
                                          sacc,
                                          "sole_proprietorship_salary",
                                          salary_action
                                        ),
                                      else: sacc

                                  if has_expenses do
                                    existing_other =
                                      List.first(
                                        financial.sole_proprietorship_other_income_and_expenses ||
                                          []
                                      )

                                    case save_one.(
                                           "sole_proprietorship_other_income_and_expenses",
                                           existing_other,
                                           %{
                                             "sole_proprietorship_financial_info_id" =>
                                               financial.id
                                           }
                                         ) do
                                      {:error, reason} ->
                                        {:halt, {:error, reason, sacc}}

                                      {:ok, other, other_action} ->
                                        sacc =
                                          add_operation.(
                                            sacc,
                                            "sole_proprietorship_other_income_and_expenses",
                                            other_action
                                          )

                                        other =
                                          Dash.Repo.preload(
                                            other,
                                            :sole_proprietorship_personal_expenses,
                                            force: true
                                          )

                                        other_total =
                                          [
                                            expenses["food_groceries"],
                                            expenses["clothing"],
                                            expenses["electricity"],
                                            expenses["phone_gas"]
                                          ]
                                          |> Enum.filter(&is_number/1)
                                          |> Enum.sum()

                                        case save_one.(
                                               "sole_proprietorship_personal_expenses",
                                               other.sole_proprietorship_personal_expenses,
                                               %{
                                                 "sole_proprietorship_other_income_and_expenses_id" =>
                                                   other.id,
                                                 "house_rent_per_month" =>
                                                   money.(expenses["rent"]),
                                                 "children_education_per_month" =>
                                                   money.(expenses["school_fees"]),
                                                 "medical_cost_per_month" =>
                                                   money.(expenses["medical"]),
                                                 "other_personal_expense_per_month" =>
                                                   money.(other_total),
                                                 "total_personal_expense" =>
                                                   money.(expenses["total"])
                                               }
                                             ) do
                                          {:ok, _personal, action} ->
                                            {:cont,
                                             {:ok,
                                              add_operation.(
                                                sacc,
                                                "sole_proprietorship_personal_expenses",
                                                action
                                              )}}

                                          {:error, reason} ->
                                            {:halt, {:error, reason, sacc}}
                                        end
                                    end
                                  else
                                    {:cont, {:ok, sacc}}
                                  end
                              end
                          end
                        else
                          {:cont, {:ok, sacc}}
                        end
                    end
                end
              end
            end)
          end

          persist_banking_analysis = fn extraction, acc ->
            accounts = get_in(extraction, ["bank_analysis", "accounts"]) || []

            month_numbers = %{
              "january" => 1,
              "february" => 2,
              "march" => 3,
              "april" => 4,
              "may" => 5,
              "june" => 6,
              "july" => 7,
              "august" => 8,
              "september" => 9,
              "october" => 10,
              "november" => 11,
              "december" => 12
            }

            month_range = fn row ->
              month = month_numbers[String.downcase(to_string(row["month"] || ""))]
              year = row["year"]

              with true <- is_integer(year) and is_integer(month),
                   {:ok, first} <- Date.new(year, month, 1),
                   {:ok, last} <- Date.new(year, month, Calendar.ISO.days_in_month(year, month)) do
                {:ok, first, last}
              else
                _ ->
                  {:error,
                   "invalid banking analysis month #{inspect(row["month"])} #{inspect(year)}"}
              end
            end

            Enum.reduce_while(accounts, {:ok, acc}, fn account, {:ok, bacc} ->
              number = String.replace(to_string(account["account_number"] || ""), ~r/[\s-]+/, "")
              months = account["months"] || []

              application = Dash.ProductApplications.get_application_details!(application_id)

              bank_account =
                application.sole_proprietorships
                |> Enum.flat_map(fn sp ->
                  financial = sp.sole_proprietorship_financial_info

                  if is_struct(financial),
                    do: financial.sole_proprietorship_bank_accounts || [],
                    else: []
                end)
                |> Enum.find(fn row ->
                  String.replace(to_string(row.account_number || ""), ~r/[\s-]+/, "") == number and
                    number != ""
                end)

              ranges =
                months
                |> Enum.map(fn row -> {row, month_range.(row)} end)
                |> Enum.filter(fn {_row, result} -> match?({:ok, _, _}, result) end)
                |> Enum.sort_by(fn {_row, {:ok, first, _last}} ->
                  Date.to_gregorian_days(first)
                end)

              cond do
                is_nil(bank_account) ->
                  {:halt,
                   {:error, "banking analysis account not found: #{account["account_number"]}",
                    bacc}}

                ranges == [] ->
                  {:cont, {:ok, bacc}}

                true ->
                  bank_account =
                    Dash.Repo.preload(bank_account, :sole_proprietorship_banking_analysis,
                      force: true
                    )

                  existing_analysis =
                    List.first(bank_account.sole_proprietorship_banking_analysis || [])

                  {_first_row, {:ok, statement_from, _}} = List.first(ranges)
                  {_last_row, {:ok, _, statement_to}} = List.last(ranges)

                  analysis_attrs = %{
                    "sole_proprietorship_bank_account_id" => bank_account.id,
                    "statement_from" => statement_from,
                    "statement_to" => statement_to,
                    "last_transaction_date" => statement_to,
                    "average_bank_balance" => money.(account["average_balance"]),
                    "average_banking_credits" => account["average_deposit"],
                    "udfd" => %{
                      "source" => "cam_e2m",
                      "account_number" => account["account_number"],
                      "total_deposit" => account["total_deposit"]
                    }
                  }

                  case save_exact.(
                         "sole_proprietorship_banking_analysis",
                         existing_analysis,
                         analysis_attrs
                       ) do
                    {:error, reason} ->
                      {:halt, {:error, reason, bacc}}

                    {:ok, analysis, action} ->
                      bacc = add_operation.(bacc, "sole_proprietorship_banking_analysis", action)

                      analysis =
                        Dash.Repo.preload(
                          analysis,
                          :sole_proprietorship_banking_analysis_breakdowns,
                          force: true
                        )

                      breakdown_result =
                        Enum.reduce_while(ranges, {:ok, bacc}, fn {row, {:ok, first, last}},
                                                                  {:ok, macc} ->
                          balances =
                            [row["balance_10"], row["balance_20"], row["balance_30"]]
                            |> Enum.filter(&is_number/1)

                          average =
                            if balances == [],
                              do: nil,
                              else: Enum.sum(balances) / length(balances)

                          existing =
                            Enum.find(
                              analysis.sole_proprietorship_banking_analysis_breakdowns || [],
                              &(&1.statement_from == first)
                            )

                          existing =
                            if existing do
                              Dash.Repo.preload(
                                existing,
                                :sole_proprietorship_banking_analysis_breakdown_credit,
                                force: true
                              )
                            end

                          credit_attrs = %{"total_credits" => row["deposits"]}

                          existing_credit =
                            if existing,
                              do: existing.sole_proprietorship_banking_analysis_breakdown_credit,
                              else: nil

                          credit_attrs =
                            if is_struct(existing_credit) do
                              Map.put(
                                credit_attrs,
                                "id",
                                existing_credit.id
                              )
                            else
                              credit_attrs
                            end

                          attrs = %{
                            "sole_proprietorship_banking_analysis_id" => analysis.id,
                            "statement_from" => first,
                            "statement_to" => last,
                            "last_transaction_date" => last,
                            "average_bank_balance" => money.(average),
                            "ten_eod" => money.(row["balance_10"]),
                            "twenty_eod" => money.(row["balance_20"]),
                            "last_day_eod" => money.(row["balance_30"]),
                            "udfd" => %{
                              "source" => "cam_e2m",
                              "month" => row["month"],
                              "year" => row["year"],
                              "deposits" => row["deposits"]
                            }
                          }

                          attrs =
                            if is_nil(existing_credit) or
                                 existing_credit.total_credits != row["deposits"] do
                              Map.put(
                                attrs,
                                "sole_proprietorship_banking_analysis_breakdown_credit",
                                credit_attrs
                              )
                            else
                              attrs
                            end

                          case save_exact.(
                                 "sole_proprietorship_banking_analysis_breakdown",
                                 existing,
                                 attrs
                               ) do
                            {:ok, _record, breakdown_action} ->
                              {:cont,
                               {:ok,
                                add_operation.(
                                  macc,
                                  "sole_proprietorship_banking_analysis_breakdown",
                                  breakdown_action
                                )}}

                            {:error, reason} ->
                              {:halt, {:error, reason, macc}}
                          end
                        end)

                      case breakdown_result do
                        {:ok, result_acc} -> {:cont, {:ok, result_acc}}
                        {:error, reason, result_acc} -> {:halt, {:error, reason, result_acc}}
                      end
                  end
              end
            end)
          end

          persist_case_extras = fn extraction, acc ->
            app = Dash.ProductApplications.get_application_details!(application_id)
            fees = Map.get(extraction, "fees") || %{}

            fee_result =
              if nonblank.(fees["total"]) do
                existing_fee =
                  Enum.find(app.loan_application_fee || [], &(&1.fee_type == "Processing"))

                save_one.("loan_application_fee", existing_fee, %{
                  "application_id" => application_id,
                  "fee_type" => "Processing",
                  "fee_amount" => money.(fees["total"]),
                  "net_fees" => money.(fees["balance"])
                })
              else
                {:ok, nil, nil}
              end

            case fee_result do
              {:error, reason} ->
                {:error, reason, acc}

              {:ok, _fee, fee_action} ->
                acc =
                  if fee_action,
                    do: add_operation.(acc, "loan_application_fee", fee_action),
                    else: acc

                sanction =
                  if app.sanction_details,
                    do: Dash.Repo.preload(app.sanction_details, :insurance, force: true),
                    else: nil

                insurance_rows =
                  if sanction do
                    insurance = Map.get(extraction, "insurance") || %{}

                    [
                      %{
                        "insurance_type" => "Life",
                        "insured_for" => "Loan",
                        "sum_insured" => get_in(insurance, ["life", "sum_assured"]),
                        "premium" => get_in(insurance, ["life", "premium_total"]),
                        "coverage_period" => get_in(insurance, ["life", "coverage_term_years"]),
                        "details" => %{
                          "source" => "cam_e2m",
                          "base_loan" => insurance["base_loan"],
                          "premium_ex_tax" => get_in(insurance, ["life", "premium_ex_tax"]),
                          "gst" => get_in(insurance, ["life", "gst"]),
                          "total_insurance" => insurance["total"],
                          "loan_plus_insurance" => insurance["loan_plus_insurance"]
                        }
                      },
                      %{
                        "insurance_type" => "Property",
                        "insured_for" => "Property",
                        "sum_insured" => get_in(insurance, ["general", "sum_insured"]),
                        "premium" => get_in(insurance, ["general", "premium_total"]),
                        "coverage_period" => get_in(insurance, ["general", "policy_term_years"]),
                        "details" => %{
                          "source" => "cam_e2m",
                          "base_loan" => insurance["base_loan"],
                          "total_insurance" => insurance["total"],
                          "loan_plus_insurance" => insurance["loan_plus_insurance"]
                        }
                      }
                    ]
                    |> Enum.filter(fn row ->
                      nonblank.(row["sum_insured"]) or nonblank.(row["premium"])
                    end)
                  else
                    []
                  end

                insurance_result =
                  Enum.reduce_while(insurance_rows, {:ok, acc}, fn row, {:ok, iacc} ->
                    existing =
                      Enum.find(
                        sanction.insurance || [],
                        fn insurance ->
                          get_in(insurance.udfd || %{}, ["source"]) == "cam_e2m" and
                            insurance.type_of_insurance == row["insurance_type"]
                        end
                      )

                    case save_exact.("sanction_details_insurance", existing, %{
                           "sanction_details_id" => sanction.id,
                           "type_of_insurance" => row["insurance_type"],
                           "insured_for" => row["insured_for"],
                           "sum_insured" => money.(row["sum_insured"]),
                           "premium_amount_including_gst" => money.(row["premium"]),
                           "coverage_period" => row["coverage_period"],
                           "udfd" => row["details"]
                         }) do
                      {:ok, _record, action} ->
                        {:cont, {:ok, add_operation.(iacc, "sanction_details_insurance", action)}}

                      {:error, reason} ->
                        {:halt, {:error, reason, iacc}}
                    end
                  end)

                case insurance_result do
                  {:error, reason, iacc} ->
                    {:error, reason, iacc}

                  {:ok, acc} ->
                    deviations = Map.get(extraction, "deviations") || []

                    Enum.reduce_while(deviations, {:ok, acc}, fn reason, {:ok, dacc} ->
                      existing =
                        Enum.find(app.deviations || [], fn row ->
                          String.trim(row.reason || "") == String.trim(to_string(reason || ""))
                        end)

                      case save_one.("deviation", existing, %{
                             "application_id" => application_id,
                             "reason" => reason,
                             "type" => "CAM"
                           }) do
                        {:ok, _record, action} ->
                          {:cont, {:ok, add_operation.(dacc, "deviation", action)}}

                        {:error, error} ->
                          {:halt, {:error, error, dacc}}
                      end
                    end)
                end
            end
          end

          if Map.get(prior, "status") == "completed" and
               Map.get(prior, "source_attachment_key") == source_key do
            {:ok, prior}
          else
            base = %{"operations" => []}

            with {:ok, extraction} <- load_extraction.(),
                 applicants when is_list(applicants) <- Map.get(extraction, "applicants") || [] do
              applicant_result =
                Enum.reduce_while(applicants, {:ok, base}, fn applicant, {:ok, acc} ->
                  name = Map.get(applicant, "name")

                  existing_app = Dash.ProductApplications.get_application_details!(application_id)

                  existing_sp =
                    Enum.find(existing_app.sole_proprietorships || [], fn sp ->
                      normalized_name.(sp.name) == normalized_name.(name)
                    end)

                  sp_attrs = %{
                    "application_id" => application_id,
                    "name" => name,
                    "email" => Map.get(applicant, "email"),
                    "mobile_number" => Map.get(applicant, "mobile_number"),
                    "applicant_type" =>
                      exact_option.(Map.get(applicant, "applicant_type"), [
                        "Applicant",
                        "Co-Applicant",
                        "Guarantor",
                        "Minor Applicant"
                      ]),
                    "relationship_with_applicant" =>
                      exact_option.(Map.get(applicant, "relationship_with_applicant"), [
                        "Self",
                        "Son",
                        "Spouse",
                        "Wife",
                        "Mother",
                        "Father",
                        "Brother",
                        "Sister",
                        "Uncle",
                        "Aunt",
                        "GrandFather",
                        "GrandMother",
                        "Niece"
                      ]),
                    "dob" => parse_date.(Map.get(applicant, "dob")),
                    "marital_status" =>
                      exact_option.(Map.get(applicant, "marital_status"), [
                        "Unmarried",
                        "Married",
                        "Widowed",
                        "Divorced"
                      ]),
                    "educational_qualification" =>
                      exact_option.(Map.get(applicant, "educational_qualification"), [
                        "Commerce",
                        "Science",
                        "Arts",
                        "MBA",
                        "MCA",
                        "Illiterate",
                        "5th",
                        "8th",
                        "10th",
                        "12th",
                        "BCom",
                        "BSc",
                        "BA",
                        "BBA",
                        "BCA",
                        "BTech",
                        "MTech",
                        "CA",
                        "ICWA",
                        "MA",
                        "MSc",
                        "LLB",
                        "MCom"
                      ]),
                    "profile_segment" =>
                      exact_option.(Map.get(applicant, "profile_segment"), [
                        "Employed Formal",
                        "Employed Informal",
                        "Self Employed",
                        "Not Working"
                      ])
                  }

                  case save_one.("sole_proprietorship", existing_sp, sp_attrs) do
                    {:error, reason} ->
                      {:halt, {:error, reason, acc}}

                    {:ok, sp, action} ->
                      acc = add_operation.(acc, "sole_proprietorship", action)

                      sp =
                        Dash.Repo.preload(
                          sp,
                          [
                            :sole_proprietorship_kyc_info,
                            :sole_proprietorship_employment_info,
                            :sole_proprietorship_business_info,
                            sole_proprietorship_credit_info: [:sole_proprietorship_existing_loans],
                            sole_proprietorship_financial_info: [
                              :sole_proprietorship_bank_accounts
                            ]
                          ],
                          force: true
                        )

                      employment = Map.get(applicant, "employment") || %{}

                      {acc, child_error} =
                        if Enum.any?(
                             ["employer_name", "designation", "start_date"],
                             &nonblank.(employment[&1])
                           ) do
                          existing = List.first(sp.sole_proprietorship_employment_info || [])

                          attrs = %{
                            "sole_proprietorship_id" => sp.id,
                            "employer_name" => employment["employer_name"],
                            "designation" => employment["designation"],
                            "joining_date" => parse_date.(employment["start_date"]),
                            "total_experience" => employment["total_experience_years"]
                          }

                          case save_one.("sole_proprietorship_employment_info", existing, attrs) do
                            {:ok, _record, child_action} ->
                              {add_operation.(
                                 acc,
                                 "sole_proprietorship_employment_info",
                                 child_action
                               ), nil}

                            {:error, reason} ->
                              {acc, reason}
                          end
                        else
                          {acc, nil}
                        end

                      pan = get_in(applicant, ["pan", "document_uid"])

                      {acc, child_error} =
                        if is_nil(child_error) and nonblank.(pan) do
                          existing =
                            Enum.find(
                              sp.sole_proprietorship_kyc_info || [],
                              &(&1.document_type == "PAN")
                            )

                          case save_one.("sole_proprietorship_kyc_info", existing, %{
                                 "sole_proprietorship_id" => sp.id,
                                 "document_type" => "PAN",
                                 "document_uid" =>
                                   String.upcase(String.replace(to_string(pan), ~r/\s+/, ""))
                               }) do
                            {:ok, _record, child_action} ->
                              {add_operation.(acc, "sole_proprietorship_kyc_info", child_action),
                               nil}

                            {:error, reason} ->
                              {acc, reason}
                          end
                        else
                          {acc, child_error}
                        end

                      {acc, child_error} =
                        if is_nil(child_error) and nonblank.(Map.get(applicant, "business_name")) do
                          existing = List.first(sp.sole_proprietorship_business_info || [])

                          case save_one.("sole_proprietorship_business_info", existing, %{
                                 "sole_proprietorship_id" => sp.id,
                                 "business_name" => Map.get(applicant, "business_name")
                               }) do
                            {:ok, _record, child_action} ->
                              {add_operation.(
                                 acc,
                                 "sole_proprietorship_business_info",
                                 child_action
                               ), nil}

                            {:error, reason} ->
                              {acc, reason}
                          end
                        else
                          {acc, child_error}
                        end

                      credit_result =
                        if is_nil(child_error) do
                          Enum.reduce_while(
                            Map.get(applicant, "credit_reports") || [],
                            {:ok, acc},
                            fn report, {:ok, cacc} ->
                              bureau =
                                exact_option.(report["credit_bureau"], [
                                  "Equifax Lite",
                                  "Cibil Commercial (CMR)",
                                  "CRIF Business Credit",
                                  "Equifax Commercial",
                                  "Experian Commercial",
                                  "Hunter",
                                  "CIBIL",
                                  "Equifax",
                                  "CRIF",
                                  "Experian"
                                ])

                              existing_credit =
                                Enum.find(sp.sole_proprietorship_credit_info || [], fn credit ->
                                  String.downcase(credit.credit_bureau || "") ==
                                    String.downcase(bureau || "")
                                end)

                              case save_one.(
                                     "sole_proprietorship_credit_info",
                                     existing_credit,
                                     %{
                                       "sole_proprietorship_id" => sp.id,
                                       "credit_bureau" => bureau,
                                       "credit_score" => report["credit_score"],
                                       "scored_score_date" =>
                                         parse_date.(report["scored_score_date"])
                                     }
                                   ) do
                                {:error, reason} ->
                                  {:halt, {:error, reason, cacc}}

                                {:ok, credit, credit_action} ->
                                  cacc =
                                    add_operation.(
                                      cacc,
                                      "sole_proprietorship_credit_info",
                                      credit_action
                                    )

                                  credit =
                                    Dash.Repo.preload(credit, :sole_proprietorship_existing_loans,
                                      force: true
                                    )

                                  loan_result =
                                    Enum.reduce_while(
                                      report["existing_loans"] || [],
                                      {:ok, cacc},
                                      fn loan, {:ok, lacc} ->
                                        lender = loan["lender_name"]

                                        existing_loan =
                                          Enum.find(
                                            credit.sole_proprietorship_existing_loans || [],
                                            fn row ->
                                              normalized_name.(row.lender_name) ==
                                                normalized_name.(lender)
                                            end
                                          )

                                        case save_one.(
                                               "sole_proprietorship_existing_loans",
                                               existing_loan,
                                               %{
                                                 "sole_proprietorship_credit_info_id" =>
                                                   credit.id,
                                                 "lender_name" => lender,
                                                 "loan_type" =>
                                                   exact_option.(loan["loan_type"], [
                                                     "Secured",
                                                     "Unsecured"
                                                   ]),
                                                 "loan_subtype" =>
                                                   exact_option.(loan["loan_subtype"], [
                                                     "HomeLoan",
                                                     "LoanAgainstProperty",
                                                     "LoanAgainstSecurities",
                                                     "Gold Loan",
                                                     "Agri Loan"
                                                   ]),
                                                 "loan_status" =>
                                                   exact_option.(loan["loan_status"], [
                                                     "active",
                                                     "suite_filed",
                                                     "settled",
                                                     "foreclosed",
                                                     "write-off"
                                                   ]),
                                                 "ownership_type" =>
                                                   exact_option.(loan["ownership_type"], [
                                                     "individual",
                                                     "joint",
                                                     "guarantor"
                                                   ]),
                                                 "loan_amount" => money.(loan["loan_amount"]),
                                                 "outstanding_amount" =>
                                                   money.(loan["outstanding_amount"]),
                                                 "monthly_obligations" =>
                                                   money.(
                                                     loan["monthly_obligations"] ||
                                                       loan["monthly_obligation"]
                                                   ),
                                                 "overdue" => money.(loan["overdue_amount"]),
                                                 "interest_rate" => loan["interest_rate_percent"],
                                                 "loan_start_date" =>
                                                   parse_date.(loan["loan_start_date"]),
                                                 "loan_closed_date" =>
                                                   parse_date.(loan["loan_closed_date"]),
                                                 "obligated_for_foir" =>
                                                   loan["obligated_for_foir"]
                                               }
                                             ) do
                                          {:ok, _record, loan_action} ->
                                            {:cont,
                                             {:ok,
                                              add_operation.(
                                                lacc,
                                                "sole_proprietorship_existing_loans",
                                                loan_action
                                              )}}

                                          {:error, reason} ->
                                            {:halt, {:error, reason, lacc}}
                                        end
                                      end
                                    )

                                  case loan_result do
                                    {:ok, loan_acc} ->
                                      {:cont, {:ok, loan_acc}}

                                    {:error, reason, loan_acc} ->
                                      {:halt, {:error, reason, loan_acc}}
                                  end
                              end
                            end
                          )
                        else
                          {:error, child_error, acc}
                        end

                      case credit_result do
                        {:error, reason, error_acc} ->
                          {:halt, {:error, reason, error_acc}}

                        {:ok, acc} ->
                          accounts = Map.get(applicant, "bank_accounts") || []

                          bank_result =
                            if accounts == [] do
                              {:ok, acc}
                            else
                              existing_financial = sp.sole_proprietorship_financial_info

                              case save_one.(
                                     "sole_proprietorship_financial_info",
                                     existing_financial,
                                     %{
                                       "sole_proprietorship_id" => sp.id
                                     }
                                   ) do
                                {:error, reason} ->
                                  {:error, reason, acc}

                                {:ok, financial, financial_action} ->
                                  acc =
                                    add_operation.(
                                      acc,
                                      "sole_proprietorship_financial_info",
                                      financial_action
                                    )

                                  financial =
                                    Dash.Repo.preload(
                                      financial,
                                      :sole_proprietorship_bank_accounts,
                                      force: true
                                    )

                                  Enum.reduce_while(accounts, {:ok, acc}, fn account,
                                                                             {:ok, bacc} ->
                                    number = account["account_number"]

                                    normalized_number =
                                      String.replace(to_string(number || ""), ~r/[\s-]+/, "")

                                    existing_account =
                                      Enum.find(
                                        financial.sole_proprietorship_bank_accounts || [],
                                        fn row ->
                                          String.replace(
                                            to_string(row.account_number || ""),
                                            ~r/[\s-]+/,
                                            ""
                                          ) == normalized_number and
                                            normalized_number != ""
                                        end
                                      )

                                    case save_one.(
                                           "sole_proprietorship_bank_account",
                                           existing_account,
                                           %{
                                             "sole_proprietorship_financial_info_id" =>
                                               financial.id,
                                             "account_holder_name" =>
                                               account["account_holder_name"],
                                             "account_number" => number,
                                             "account_type" =>
                                               exact_option.(account["account_type"], [
                                                 "Savings",
                                                 "Current",
                                                 "CC/OD"
                                               ]),
                                             "bank_name" => account["bank_name"],
                                             "comments_on_banking" =>
                                               account["comments_on_banking"]
                                           }
                                         ) do
                                      {:ok, _record, bank_action} ->
                                        {:cont,
                                         {:ok,
                                          add_operation.(
                                            bacc,
                                            "sole_proprietorship_bank_account",
                                            bank_action
                                          )}}

                                      {:error, reason} ->
                                        {:halt, {:error, reason, bacc}}
                                    end
                                  end)
                              end
                            end

                          case bank_result do
                            {:ok, final_acc} -> {:cont, {:ok, final_acc}}
                            {:error, reason, error_acc} -> {:halt, {:error, reason, error_acc}}
                          end
                      end
                  end
                end)

              case applicant_result do
                {:error, reason, acc} ->
                  fail.(reason, acc)

                {:ok, acc} ->
                  case persist_supplemental.(extraction, acc) do
                    {:error, reason, supplemental_acc} ->
                      fail.(reason, supplemental_acc)

                    {:ok, acc} ->
                      app = Dash.ProductApplications.get_application_details!(application_id)
                      loan = Map.get(extraction, "loan_requirement") || %{}
                      approved_by = get_in(extraction, ["approvals", "approved_by"]) || %{}

                      top_level = [
                        {"loan_requirement", app.loan_requirement,
                         %{
                           "application_id" => application_id,
                           "applied_loan_amount" => money.(loan["applied_loan_amount"]),
                           "end_use" =>
                             exact_option.(loan["end_use"], [
                               "Construction of Residential Property",
                               "Construction of Commercial Property",
                               "Renovation / Extension of Residence",
                               "Renovation / Extension of Commercial Property",
                               "Working Capital",
                               "Machinery Purchase",
                               "Capex",
                               "Cattle Purchase",
                               "Agri / Allied Agri Inputs",
                               "Other Revenue Generation Activities",
                               "Consolidation of Loans",
                               "Children Education",
                               "Marriage",
                               "Healthcare",
                               "Other Personal Purpose"
                             ])
                         }},
                        {"sanction_details", app.sanction_details,
                         %{
                           "application_id" => application_id,
                           "loan_amount" =>
                             money.(get_in(extraction, ["sanction_details", "loan_amount"])),
                           "loan_type" =>
                             exact_option.(
                               get_in(extraction, ["sanction_details", "loan_type"]),
                               ["Home", "LAP", "BL", "PL"]
                             ),
                           "tenure_type" =>
                             exact_option.(
                               get_in(extraction, ["sanction_details", "tenure_type"]),
                               ["Days", "Months"]
                             ),
                           "tenure" => get_in(extraction, ["sanction_details", "tenure"]),
                           "rate_of_interest" =>
                             get_in(extraction, ["sanction_details", "rate_of_interest"]),
                           "installment" =>
                             money.(get_in(extraction, ["sanction_details", "installment"])),
                           "approved_by" => approved_by["employee_name"],
                           "approval_level" => approved_by["designation"]
                         }},
                        {"property_info", List.first(app.property_info || []),
                         %{
                           "application_id" => application_id,
                           "property_type" =>
                             exact_option.(
                               get_in(extraction, ["property_info", "property_type"]),
                               ["Residential", "Commercial", "Mixed Use"]
                             ),
                           "occupancy_type" =>
                             exact_option.(
                               get_in(extraction, ["property_info", "occupancy_type"]),
                               ["Rented Out", "Self Occupied", "Vacant", "Partially Rented"]
                             ),
                           "construction_progress" =>
                             get_in(extraction, ["property_info", "construction_progress"]),
                           "agreement_value" =>
                             money.(get_in(extraction, ["property_info", "agreement_value"])),
                           "stamp_duty_and_fees" =>
                             money.(
                               get_in(extraction, ["property_info", "stamp_duty_registration"])
                             ),
                           "final_collateral_value" =>
                             money.(
                               get_in(extraction, ["property_info", "final_collateral_value"])
                             )
                         }}
                      ]

                      final_result =
                        Enum.reduce_while(top_level, {:ok, acc}, fn {entity, existing, attrs},
                                                                    {:ok, tacc} ->
                          meaningful = compact_attrs.(Map.delete(attrs, "application_id"))

                          if map_size(meaningful) == 0 do
                            {:cont, {:ok, tacc}}
                          else
                            save_result =
                              if entity == "sanction_details",
                                do: save_exact.(entity, existing, attrs),
                                else: save_one.(entity, existing, attrs)

                            case save_result do
                              {:ok, _record, action} ->
                                {:cont, {:ok, add_operation.(tacc, entity, action)}}

                              {:error, reason} ->
                                {:halt, {:error, reason, tacc}}
                            end
                          end
                        end)

                      case final_result do
                        {:error, reason, error_acc} ->
                          fail.(reason, error_acc)

                        {:ok, final_acc} ->
                          case persist_banking_analysis.(extraction, final_acc) do
                            {:error, reason, error_acc} ->
                              fail.(reason, error_acc)

                            {:ok, banking_acc} ->
                              case persist_case_extras.(extraction, banking_acc) do
                                {:error, reason, error_acc} ->
                                  fail.(reason, error_acc)

                                {:ok, final_acc} ->
                                  operations = final_acc["operations"] || []
                                  created = Enum.count(operations, &(&1["action"] == "created"))
                                  updated = Enum.count(operations, &(&1["action"] == "updated"))

                                  unchanged =
                                    Enum.count(operations, &(&1["action"] == "unchanged"))

                                  {:ok,
                                   %{
                                     "status" => "completed",
                                     "source_attachment_key" => source_key,
                                     "schema_version" => Map.get(extraction, "schema_version"),
                                     "applicant_count" => length(applicants),
                                     "operation_count" => length(operations),
                                     "created_count" => created,
                                     "updated_count" => updated,
                                     "unchanged_count" => unchanged,
                                     "operations" => operations,
                                     "render_component" =>
                                       render.("E2m Schema Persistence", [
                                         ["Status", "completed"],
                                         ["Applicants", to_string(length(applicants))],
                                         ["Created", to_string(created)],
                                         ["Updated", to_string(updated)],
                                         ["Unchanged", to_string(unchanged)]
                                       ])
                                   }}
                              end
                          end
                      end
                  end
              end
            else
              {:error, reason} -> fail.(reason, base)
              _ -> fail.("E2M_APPLICANTS_INVALID", base)
            end
          end
        end
      ]

      complete_step = [
        "e2m_complete_0",
        "Complete E2m CAM Extraction",
        [
          ["e2m_persist_0"],
          fn _inputs, results, _ctx ->
            get_in(results, ["e2m_persist_0", "status"]) == "completed"
          end
        ],
        fn _inputs, results, _message, _ctx ->
          merged = Map.get(results, "e2m_merge_0") || %{}
          persisted = Map.get(results, "e2m_persist_0") || %{}

          {:completed,
           %{
             "status" => Map.get(merged, "status"),
             "pipeline_variant" => "E2m",
             "schema_version" => Map.get(merged, "schema_version"),
             "application_id" => Map.get(merged, "application_id"),
             "applicant_count" => Map.get(merged, "applicant_count"),
             "review_issue_count" => Map.get(merged, "review_issue_count"),
             "extraction_attachment_key" => Map.get(merged, "extraction_attachment_key"),
             "manifest_attachment_key" => Map.get(merged, "manifest_attachment_key"),
             "application_publish_status" => Map.get(merged, "application_publish_status"),
             "schema_persist_status" => Map.get(persisted, "status"),
             "schema_persist_created_count" => Map.get(persisted, "created_count"),
             "schema_persist_updated_count" => Map.get(persisted, "updated_count"),
             "render_component" =>
               render.("E2m CAM Extraction Complete", [
                 ["Status", Map.get(merged, "status") || "completed"],
                 ["Canonical artifact", Map.get(merged, "extraction_attachment_key") || "—"]
               ])
           }}
        end
      ]

      steps =
        [intake_step, split_step] ++
          submit_steps ++
          poll_steps ++
          result_steps ++
          [merge_step, persist_step, complete_step]

      [steps, %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
