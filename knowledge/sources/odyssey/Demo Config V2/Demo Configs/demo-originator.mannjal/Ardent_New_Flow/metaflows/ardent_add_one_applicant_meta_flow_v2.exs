# MetaFlow: add applicant records that are absent from an existing Ardent application.
#
# This flow NEVER creates or updates an application. It resolves an existing application
# by lender_unique_id (mapped from result.application.application_code, exactly as the
# create flow maps it), compares Source Applicant IDs, and inserts only the co-applicants
# that are not already stored.
#
# It deliberately mirrors ardent_crm_import_workflow.updated.exs for every shared concern:
# ZIP input shape, source path resolution, PERSON mapping, udf pipeline, address mapping,
# document filename parsing, document_type vocabulary and KYC attachment merging. A record
# created by this flow must be indistinguishable from one the create flow would have made.
#
# ── THREE THINGS TO VERIFY BEFORE RUNNING ON ANYTHING REAL ────────────────────────────
#   V1. Dash.OpenAICaller.insert_juice_to_db/2 merge semantics. This flow assumes it
#       APPENDS the entities in the payload to the application. If it REPLACES the
#       collection instead, this flow will wipe the existing primary and co-applicants.
#       Confirm against the Dash source, then run once on a throwaway application.
#   V2. CONFIRMED on 17-Sep-2026: Dash.Applications.get_application!/1 does NOT preload
#       the entity collections. :load_application_entities now calls Dash.Repo.preload/2
#       per association. If that module or an association name is wrong, the flow fails
#       with a "collections" report naming the association and the reason — hand that
#       error straight to Codex. Never remove the guard to make the error go away.
#   V3. The product id is kept aligned with the current Ardent CRM import flow.
#   V4. ROOT CAUSE, confirmed 17-Sep-2026: the create flow's udf pipeline calls
#       strip_unmapped_ids, and Macro.underscore("Source Applicant ID") is
#       "source _applicant _id" — it ends in "_id", so the key is DELETED before storage.
#       Same for "Source Lead ID" and "Source Address ID". No existing application carries
#       an Ardent applicant ID. This flow therefore matches on PAN / Aadhaar / name+mobile.
#       Fix the create flow (see the accompanying note) so future imports store a real
#       reference; this flow already prefers it automatically when present.
# ──────────────────────────────────────────────────────────────────────────────────────

ardent_product_id = "cfe01fd2-dcc1-4d86-a449-5e2c0500b9ea"

# Third stage of this product. Confirmed from the application page on 17-Sep-2026:
# Application Creation -> Application and Case Preparation -> Credit Review and Decision
# -> Sanction and Disbursal -> Post-Disbursal and PDD
ardent_review_stage = "Credit Review and Decision"

# Confirmed from the application's task_role_assignments. NOTE: ubl_maker currently has
# no user assigned on application 31dba3a1, so the task will be created but may land
# unassigned until someone is mapped to that role.
ardent_maker_role = "maker:role:ubl_maker"

# ── Stage-3 human review task ─────────────────────────────────────────────────
#
# Every entity this flow inserts is stamped with udfd["Ardent Review Status"] =
# "Pending Review". This view renders every borrower carrying that stamp, across
# all twelve borrower sections, so a maker can check and correct what the CRM sent.
#
# Section vocabulary confirmed from the Dash borrower page (subject_type values):
#   dependent_info · kyc_info · business_info · employment_info · credit_info
#   verification_details · itr_and_financials · bank_accounts · gst
#   other_income_and_expenses · salary
# layout_key is always "sole_proprietorship_" <> subject_type.
#
# Form modules are resolved AT RENDER TIME with Code.ensure_loaded?/1 rather than
# hardcoded. Only DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent is
# confirmed (from sister_concern_handling_event); the rest follow the same
# camelized pattern but are unverified. A section whose module does not load
# degrades to a read-only table and is named in the "Sections not editable" list,
# so nothing fails silently and you can see exactly which modules to correct.

review_task_view_ast =
  quote do
    fn application, _user ->
      alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

      get2 = fn
        map, atom_key, string_key when is_map(map) -> Map.get(map, atom_key) || Map.get(map, string_key)
        _value, _atom_key, _string_key -> nil
      end

      as_list = fn
        value when is_list(value) -> value
        value when is_map(value) -> [value]
        _ -> []
      end

      format_value = fn
        nil -> "-"
        "" -> "-"
        value when is_binary(value) -> value
        value when is_boolean(value) -> if(value, do: "Yes", else: "No")
        value when is_list(value) -> Enum.map_join(value, ", ", fn item -> if(is_map(item), do: "Available", else: to_string(item)) end)
        value when is_map(value) -> "Available"
        value -> to_string(value)
      end

      app_id = get2.(application, :id, "id")
      product_record = get2.(application, :product, "product")
      product_id = get2.(product_record, :id, "id") || get2.(application, :product_id, "product_id")

      # Borrowers this flow inserted and that no one has signed off yet.
      pending_entities =
        application
        |> get2.(:sole_proprietorships, "sole_proprietorships")
        |> as_list.()
        |> Enum.filter(fn entity ->
          udf = get2.(entity, :udfd, "udfd") || %{}
          to_string(Map.get(udf, "Ardent Review Status") || "") == "Pending Review"
        end)

      sections = [
        {"KYC information", "kyc_info"},
        {"Business information", "business_info"},
        {"Employment information", "employment_info"},
        {"Credit information", "credit_info"},
        {"Verification details", "verification_details"},
        {"ITR and financials", "itr_and_financials"},
        {"Bank accounts", "bank_accounts"},
        {"GST", "gst"},
        {"Other income and expenses", "other_income_and_expenses"},
        {"Dependent information", "dependent_info"},
        {"Salary", "salary"}
      ]

      resolve_module = fn subject_type ->
        module =
          Module.concat([
            "DashWeb",
            "SoleProprietorship",
            Macro.camelize(subject_type) <> "Live",
            "FormComponent"
          ])

        if Code.ensure_loaded?(module), do: module, else: nil
      end

      record_rows = fn record ->
        udfd = get2.(record, :udfd, "udfd") || %{}

        scalar_rows =
          record
          |> Map.to_list()
          |> Enum.reject(fn {key, value} ->
            key_text = to_string(key)

            key_text in ["__struct__", "__meta__", "id", "application_id", "inserted_at", "updated_at", "udfd"] or
              String.ends_with?(key_text, "_id") or is_map(value) or is_list(value)
          end)
          |> Enum.map(fn {key, value} -> [to_string(key), format_value.(value)] end)

        udf_rows = Enum.map(Map.to_list(udfd), fn {key, value} -> [to_string(key), format_value.(value)] end)

        case scalar_rows ++ udf_rows do
          [] -> [["No data captured", "-"]]
          rows -> rows
        end
      end

      section_block = fn entity, {label, subject_type} ->
        assoc_key = "sole_proprietorship_" <> subject_type
        records = (get2.(entity, String.to_atom(assoc_key), assoc_key)) |> as_list.()
        entity_id = get2.(entity, :id, "id")
        entity_name = get2.(entity, :name, "name")
        module = resolve_module.(subject_type)

        cond do
          is_nil(module) ->
            rows = Enum.flat_map(records, record_rows)
            rows = if rows == [], do: [["No records", "-"]], else: rows
            ["table", [label <> "  (read-only — form module not available)", [["Field", "Value"] | rows]]]

          true ->
            module_assigns = %{
              application_id: app_id,
              sole_proprietorship_id: entity_id,
              sole_proprietorship_name: entity_name
            }

            [
              "table_form",
              %{
                title: label,
                records: records,
                row_id: fn rec ->
                  (get2.(rec, :id, "id") || to_string(System.unique_integer([:positive]))) |> to_string()
                end,
                columns: [
                  %{
                    label: "Summary",
                    render: fn rec ->
                      rec
                      |> record_rows.()
                      |> Enum.take(4)
                      |> Enum.map_join(" · ", fn [k, v] -> k <> ": " <> v end)
                    end
                  },
                  AttachmentHelpers.column(assoc_key)
                ],
                form: %{
                  action_form: [
                    target_module: module,
                    inner_id:
                      "ardent-review-" <> subject_type <> "-" <> to_string(entity_id || :new) <>
                        "-" <> Integer.to_string(System.unique_integer([:positive])),
                    layout_key: assoc_key,
                    module_assigns: module_assigns
                  ],
                  on_new: fn _ctx -> %{action: :new, module_assigns: module_assigns} end,
                  on_edit: fn rec, _ctx ->
                    %{action: :edit, module_assigns: Map.put(module_assigns, :record, rec)}
                  end
                }
              }
            ]
        end
      end

      borrower_identity_table = fn entity ->
        udf = get2.(entity, :udfd, "udfd") || %{}
        current = get2.(entity, :current_address, "current_address") || %{}

        address_line =
          [
            get2.(current, :address, "address"),
            get2.(current, :city, "city"),
            get2.(current, :state, "state"),
            get2.(current, :pincode, "pincode")
          ]
          |> Enum.reject(&(&1 in [nil, ""]))
          |> Enum.join(", ")

        rows = [
          ["Name", format_value.(get2.(entity, :name, "name"))],
          ["Applicant type", format_value.(get2.(entity, :applicant_type, "applicant_type"))],
          ["Mobile", format_value.(get2.(entity, :mobile_number, "mobile_number"))],
          ["Email", format_value.(get2.(entity, :email, "email"))],
          ["Date of birth", format_value.(get2.(entity, :dob, "dob"))],
          ["Gender", format_value.(get2.(entity, :gender, "gender"))],
          ["Marital status", format_value.(get2.(entity, :marital_status, "marital_status"))],
          ["Current address", format_value.(address_line)],
          ["Share percentage", format_value.(Map.get(udf, "Share Percentage"))],
          ["Is financial applicant", format_value.(Map.get(udf, "Is Financial Applicant"))],
          ["Source applicant category", format_value.(Map.get(udf, "Source Applicant Category"))],
          ["Added by Ardent sync on", format_value.(Map.get(udf, "Ardent Added On"))]
        ]

        ["table", ["Borrower record — check every field against the source CRM export", [["Field", "Value"] | rows]]]
      end

      borrower_tab = fn entity ->
        entity_id = get2.(entity, :id, "id")
        entity_name = format_value.(get2.(entity, :name, "name"))

        open_link =
          if product_id && app_id && entity_id do
            [
              "button_link",
              "Open full borrower record",
              "/products/#{product_id}/applications/#{app_id}?subject_id=#{entity_id}&subject=entity"
            ]
          else
            ["text", "Borrower record link unavailable"]
          end

        unavailable =
          sections
          |> Enum.reject(fn {_label, subject_type} -> resolve_module.(subject_type) end)
          |> Enum.map_join(", ", fn {label, _subject_type} -> label end)

        note =
          if unavailable == "" do
            ["text", "Every section below is editable. Correct anything the CRM sent wrong, then complete this task."]
          else
            ["text", "Sections not editable in this task (shown read-only — open the borrower record to edit): " <> unavailable]
          end

        [
          "borrower-" <> to_string(entity_id),
          ["text", entity_name],
          [
            "multi",
            [
              note,
              open_link,
              borrower_identity_table.(entity)
            ] ++ Enum.map(sections, fn section -> section_block.(entity, section) end)
          ]
        ]
      end

      case pending_entities do
        [] ->
          [
            [
              "ardent-new-data-review",
              ["text", "Ardent — New Applicant Review"],
              ["table", ["Nothing pending", [["Status", "Detail"], ["No borrower is marked Pending Review", "-"]]]]
            ]
          ]

        entities ->
          [
            [
              "ardent-new-data-review",
              ["text", "Ardent — New Applicant Review"],
              ["tabs", Enum.map(entities, borrower_tab)]
            ]
          ]
      end
    end
  end

review_task_view_encoded = review_task_view_ast |> Macro.to_string() |> Base.encode64()

importer_function_ast =
  quote do
    fn materialized_inputs, product_id, run_id, mode ->
      dispatch = fn dispatch, function_name, arguments ->
        case {function_name, arguments} do
          {:import, [materialized_inputs, product_id, run_id, mode]} ->
            try do
              with {:ok, package} <-
                     Dash.MetaFlows.Extensions.ZipPackage.inspect(materialized_inputs,
                       run_id: run_id,
                       zip_path: ["ardent_crm_zip", "files"],
                       extract_dir: "ardent-crm-add-applicant"
                     ),
                   {:ok, source_document} <-
                     dispatch.(dispatch, :parse_source_document, [package]),
                   :ok <- dispatch.(dispatch, :validate_product_id, [product_id]),
                   {:ok, result} <-
                     dispatch.(dispatch, :add_missing_applicants, [source_document, product_id, mode]) do
                {:ok, result}
              end
            rescue
              error -> {:error, %{"error" => Exception.message(error)}}
            catch
              kind, reason -> {:error, %{"error" => inspect({kind, reason})}}
            after
              dispatch.(dispatch, :cleanup_run, [run_id])
            end

          {:validate_product_id, [product_id]} when product_id in [nil, ""] ->
            {:error, %{"error" => "product_id is required"}}

          {:validate_product_id, [_product_id]} ->
            :ok

          # ── source parsing ────────────────────────────────────────────────────────

          {:parse_source_document, [%{"files" => files}]} ->
            json_files =
              Enum.filter(files, fn file ->
                filename = file["filename"]
                basename = Path.basename(filename)

                String.ends_with?(filename, ".json") and
                  not String.starts_with?(basename, ".") and
                  "__MACOSX" not in Path.split(filename)
              end)

            source_file_aliases =
              Map.new(json_files, fn file ->
                basename = Path.basename(file["filename"])
                {basename, dispatch.(dispatch, :canonical_source_name, [basename])}
              end)

            sources =
              Map.new(json_files, fn file ->
                basename = Path.basename(file["filename"])
                canonical_name = Map.fetch!(source_file_aliases, basename)
                {canonical_name, file["path"] |> File.read!() |> JSON.decode!()}
              end)

            documents =
              Enum.filter(files, fn file ->
                filename = file["filename"]
                basename = Path.basename(filename)

                not String.ends_with?(filename, ".json") and
                  not String.starts_with?(basename, ".") and
                  "documents" in Path.split(filename) and
                  "__MACOSX" not in Path.split(filename)
              end)

            if Map.has_key?(sources, "lead-data.json") do
              {:ok,
               %{
                 "schema_version" => 1,
                 "documents" => documents,
                 "source_files" => Enum.sort(Map.keys(source_file_aliases)),
                 "source_file_aliases" => source_file_aliases,
                 "sources" => sources
               }}
            else
              {:error,
               %{"error" => "missing required JSON file", "missing_files" => ["lead-data.json"]}}
            end

          {:canonical_source_name, [basename]} ->
            normalized = String.downcase(basename)

            cond do
              normalized == "balance_sheet.json" -> "Balance Sheet.json"
              normalized == "pl_statement.json" -> "P&L Statement.json"
              normalized == "financial_ratios.json" -> "Financial Ratios.json"
              String.match?(normalized, ~r/^gst-[^.]+\.json$/) -> "gst-data.json"
              String.match?(normalized, ~r/^itr-[^.]+\.json$/) -> "itr-data.json"
              true -> basename
            end

          # ── main path ─────────────────────────────────────────────────────────────

          {:add_missing_applicants, [%{"sources" => sources, "documents" => documents}, product_id, mode]} ->
            lead = get_in(sources, ["lead-data.json", "result"]) || %{}
            lender_unique_id = get_in(lead, ["application", "application_code"])

            if is_nil(lender_unique_id) or to_string(lender_unique_id) == "" do
              {:error,
               %{
                 "error" => "missing lender unique ID",
                 "source_path" => "result.application.application_code"
               }}
            else
              lender_unique_id = to_string(lender_unique_id)

              with {:ok, application} <-
                     dispatch.(dispatch, :resolve_application, [lender_unique_id, product_id]),
                   {:ok, stored_tokens, diagnostics} <-
                     dispatch.(dispatch, :existing_identity_tokens, [application]) do
                incoming = dispatch.(dispatch, :incoming_co_applicants, [lead])

                {supported, unsupported} =
                  incoming
                  |> Enum.reject(fn applicant ->
                    applicant
                    |> then(&dispatch.(dispatch, :applicant_identity_tokens, [&1]))
                    |> MapSet.intersection(stored_tokens)
                    |> MapSet.size()
                    |> Kernel.>(0)
                  end)
                  |> Enum.split_with(fn applicant ->
                    applicant["applicant_category"] == "PERSON"
                  end)

                applicant_checklist =
                  dispatch.(dispatch, :assess_new_applicant_checklist, [supported, documents])

                unsupported_report =
                  Enum.map(unsupported, fn applicant ->
                    %{
                      "applicant_id" =>
                        dispatch.(dispatch, :normalize_entity_id, [applicant["applicant_id"]]),
                      "applicant_category" => applicant["applicant_category"],
                      "reason" => "only PERSON co-applicants are supported by this flow"
                    }
                  end)

                base_result = %{
                  "status" => "success",
                  "lender_unique_id" => lender_unique_id,
                  "application_id" => application.id,
                  "existing_applicant_count" => Map.get(diagnostics, "entities_found", 0),
                  "stored_identifiers" => stored_tokens |> MapSet.to_list() |> Enum.sort(),
                  "diagnostics" => diagnostics,
                  "skipped_unsupported" => unsupported_report,
                  "applicant_checklist" => applicant_checklist
                }

                if applicant_checklist["decision"] == "CANNOT_PROCEED" and mode != :commit do
                  {:ok,
                   Map.merge(base_result, %{
                     "status" => "blocked",
                     "message" => "new applicant checklist cannot proceed; no applicants were added",
                     "new_applicant_count" => 0,
                     "created_applicant_ids" => [],
                     "review_task" => "not created"
                   })}
                else
                  if supported == [] do
                    {:ok,
                     base_result
                     |> Map.put("message", "no new applicants")
                     |> Map.put("new_applicant_count", 0)
                     |> Map.put("created_applicant_ids", [])}
                  else
                    if mode != :commit do
                      {:ok,
                       Map.merge(base_result, %{
                         "status" => "pending_approval",
                         "message" => "applicant checklist requires approval before insertion",
                         "new_applicant_count" => 0,
                         "created_applicant_ids" => [],
                         "review_task" => "not created"
                       })}
                    else
                    with {:ok, entities, created_ids, skipped_documents} <-
                           dispatch.(dispatch, :build_new_entities, [supported, documents]),
                         :ok <-
                           dispatch.(dispatch, :insert_new_entities, [application, entities]) do
                      task_result =
                        dispatch.(dispatch, :create_review_task, [application, created_ids])

                      {:ok,
                       base_result
                       |> Map.put("new_applicant_count", length(created_ids))
                       |> Map.put("created_applicant_ids", created_ids)
                       |> Map.put("skipped_documents", skipped_documents)
                       |> Map.put("review_task", task_result)}
                    end
                    end
                  end
                end
              else
                {:error, reason} when is_map(reason) ->
                  {:error, Map.put_new(reason, "lender_unique_id", lender_unique_id)}

                {:error, reason} ->
                  {:error,
                   %{"error" => inspect(reason), "lender_unique_id" => lender_unique_id}}
              end
            end

          # ── application resolution ────────────────────────────────────────────────

          {:resolve_application, [lender_unique_id, product_id]} ->
            case Dash.Applications.list_applications(%{
                   filters: [
                     %{field: :lender_unique_id, op: :==, value: lender_unique_id}
                   ],
                   page_size: 100
                 }) do
              {:ok, {applications, _metadata}} ->
                matches =
                  Enum.filter(applications, fn application ->
                    application.product_id == product_id and application.archived == false
                  end)

                case matches do
                  [] ->
                    {:error,
                     %{
                       "error" =>
                         "no active application found for this lender unique ID and product; this flow never creates applications",
                       "lender_unique_id" => lender_unique_id,
                       "product_id" => product_id
                     }}

                  [_first, _second | _rest] ->
                    {:error,
                     %{
                       "error" => "more than one active application found for this lender unique ID",
                       "lender_unique_id" => lender_unique_id,
                       "application_count" => length(matches)
                     }}

                  [match] ->
                    {:ok, Dash.Applications.get_application!(match.id)}
                end

              {:error, reason} ->
                {:error,
                 %{"error" => "could not look up application", "reason" => inspect(reason)}}
            end

          # ── existing applicants, matched on Source Applicant ID only ──────────────

          # ── identity matching ─────────────────────────────────────────────────────
          #
          # The create flow's udf pipeline runs strip_unmapped_ids, and
          # Macro.underscore("Source Applicant ID") == "source _applicant _id", which ends
          # in "_id". So the create flow DELETES its own Source Applicant ID before storing.
          # The same happens to "Source Lead ID" and "Source Address ID". No application
          # created by that flow carries an Ardent applicant ID anywhere.
          #
          # So we match on identifiers that ARE stored, as a token set. A stored applicant
          # and an incoming applicant are the same person if any token matches:
          #
          #   ref:<id>                    preferred; only present once the create flow is
          #                               fixed to store a non-stripped reference key
          #   pan:<normalised>            from udfd["PAN"] or a PAN row in *_kyc_info
          #   aadhaar:<normalised>        from an Aadhaar row in *_kyc_info
          #   namemobile:<name>|<mobile>  last resort, both parts required
          #
          # PAN is unique per person, so it carries the match in practice. The namemobile
          # token only decides a case where neither side has a PAN.

          {:existing_identity_tokens, [application]} ->
            {entities, collection_report} =
              dispatch.(dispatch, :load_application_entities, [application])

            tokens =
              entities
              |> Enum.flat_map(fn entity ->
                entity
                |> then(&dispatch.(dispatch, :entity_identity_tokens, [&1]))
                |> MapSet.to_list()
              end)
              |> MapSet.new()

            diagnostics = %{
              "collections" => collection_report,
              "entities_found" => length(entities),
              "udfd_keys_seen" =>
                entities
                |> Enum.flat_map(fn entity ->
                  (Map.get(entity, :udfd) || Map.get(entity, "udfd") || %{})
                  |> Map.keys()
                  |> Enum.map(&to_string/1)
                end)
                |> Enum.uniq()
                |> Enum.sort(),
              "kyc_document_types_seen" =>
                entities
                |> Enum.flat_map(fn entity ->
                  entity
                  |> then(&dispatch.(dispatch, :entity_kyc_rows, [&1]))
                  |> Enum.map(fn row ->
                    to_string(Map.get(row, "document_type") || Map.get(row, :document_type) || "")
                  end)
                end)
                |> Enum.uniq()
                |> Enum.sort()
            }

            if MapSet.size(tokens) == 0 do
              {:error,
               Map.merge(diagnostics, %{
                 "error" =>
                   "could not derive any identifier from the stored applicants; refusing to run because an empty set would create duplicate applicants",
                 "application_id" => application.id
               })}
            else
              {:ok, tokens, diagnostics}
            end

          # Reads each entity collection, preloading it when the association comes back
          # unloaded. Confirmed from a runtime dump on 17-Sep-2026: :companies,
          # :partnership_firms and :sole_proprietorships all exist on
          # %Dash.Applications.Application{} but arrive as #Ecto.Association.NotLoaded.
          # Each association is preloaded independently so one failure cannot blank the
          # others; the report is echoed into the run card.
          {:load_application_entities, [application]} ->
            [:companies, :partnership_firms, :sole_proprietorships]
            |> Enum.reduce({[], %{}}, fn association, {entities, report} ->
              outcome =
                case Map.get(application, association) do
                  value when is_list(value) ->
                    {:ok, value}

                  _unloaded ->
                    try do
                      preloaded = Dash.Repo.preload(application, association)

                      case Map.get(preloaded, association) do
                        value when is_list(value) -> {:ok, value}
                        _other -> {:error, "preload returned a non-list"}
                      end
                    rescue
                      error -> {:error, Exception.message(error)}
                    end
                end

              case outcome do
                {:ok, list} ->
                  {entities ++ list, Map.put(report, to_string(association), length(list))}

                {:error, reason} ->
                  {entities,
                   Map.put(report, to_string(association), "could not load: #{reason}")}
              end
            end)

          {:entity_identity_tokens, [entity]} ->
            udf = Map.get(entity, :udfd) || Map.get(entity, "udfd") || %{}

            reference =
              Map.get(udf, "Source Applicant ID") || Map.get(udf, :"Source Applicant ID") ||
                Map.get(udf, "Ardent Applicant Ref") || Map.get(udf, :"Ardent Applicant Ref")

            kyc_tokens =
              entity
              |> then(&dispatch.(dispatch, :entity_kyc_rows, [&1]))
              |> Enum.map(fn row ->
                dispatch.(dispatch, :kyc_row_token, [
                  Map.get(row, "document_type") || Map.get(row, :document_type),
                  Map.get(row, "document_uid") || Map.get(row, :document_uid)
                ])
              end)

            [
              dispatch.(dispatch, :identity_token, ["ref", reference]),
              dispatch.(dispatch, :identity_token, [
                "pan",
                Map.get(udf, "PAN") || Map.get(udf, :PAN)
              ]),
              dispatch.(dispatch, :name_mobile_token, [
                Map.get(entity, :name) || Map.get(entity, "name"),
                Map.get(entity, :mobile_number) || Map.get(entity, "mobile_number")
              ])
            ]
            |> Enum.concat(kyc_tokens)
            |> Enum.reject(&is_nil/1)
            |> MapSet.new()

          {:applicant_identity_tokens, [applicant]} ->
            personal = Map.get(applicant, "personal") || %{}
            business = Map.get(applicant, "business") || %{}

            [
              dispatch.(dispatch, :identity_token, ["ref", applicant["applicant_id"]]),
              dispatch.(dispatch, :kyc_row_token, [
                personal["primary_id_type"] || business["primary_id_type"],
                personal["primary_id_value"] || business["primary_id_value"]
              ]),
              dispatch.(dispatch, :kyc_row_token, [
                personal["secondary_id_type"] || business["secondary_id_type"],
                personal["secondary_id_value"] || business["secondary_id_value"]
              ]),
              dispatch.(dispatch, :name_mobile_token, [
                dispatch.(dispatch, :join_name, [personal]),
                personal["mobile"]
              ])
            ]
            |> Enum.reject(&is_nil/1)
            |> MapSet.new()

          {:entity_kyc_rows, [entity]} ->
            ["sole_proprietorship_kyc_info", "company_kyc_info", "partnership_firm_kyc_info"]
            |> Enum.flat_map(fn key ->
              value =
                Map.get(entity, key) || Map.get(entity, String.to_atom(key))

              case value do
                rows when is_list(rows) -> rows
                _other -> []
              end
            end)
            |> Enum.filter(&is_map/1)

          # Aadhaar appears as "AADHAAR" when seeded from the lead JSON and "Aadhar" when
          # derived from a filename, so both normalise to the same token.
          {:kyc_row_token, [document_type, document_uid]} ->
            normalized_type =
              document_type
              |> to_string()
              |> String.downcase()
              |> String.replace(~r/[^a-z0-9]+/, "")

            cond do
              normalized_type == "pan" ->
                dispatch.(dispatch, :identity_token, ["pan", document_uid])

              normalized_type in ["aadhaar", "aadhar", "aadharcard", "aadhaarcard"] ->
                dispatch.(dispatch, :identity_token, ["aadhaar", document_uid])

              true ->
                nil
            end

          {:identity_token, [_prefix, value]} when value in [nil, ""] ->
            nil

          {:identity_token, [prefix, value]} ->
            case dispatch.(dispatch, :normalize_token, [value]) do
              nil -> nil
              normalized -> prefix <> ":" <> normalized
            end

          {:name_mobile_token, [name, mobile]} ->
            normalized_name = dispatch.(dispatch, :normalize_token, [name])
            normalized_mobile = dispatch.(dispatch, :normalize_token, [mobile])

            if is_nil(normalized_name) or is_nil(normalized_mobile) do
              nil
            else
              "namemobile:" <> normalized_name <> "|" <> normalized_mobile
            end

          {:normalize_token, [value]} when value in [nil, ""] ->
            nil

          {:normalize_token, [value]} ->
            value
            |> to_string()
            |> String.downcase()
            |> String.replace(~r/[^a-z0-9]+/, "")
            |> case do
              "" -> nil
              normalized -> normalized
            end

          {:incoming_co_applicants, [lead]} ->
            lead
            |> Map.get("co_applicant")
            |> List.wrap()
            |> Enum.reject(&is_nil/1)

          {:assess_new_applicant_checklist, [applicants, documents]} ->
            document_evidence =
              Enum.flat_map(documents, fn file ->
                case dispatch.(dispatch, :parse_document_filename, [file["filename"]]) do
                  {:ok, metadata} ->
                    [%{
                      "name" => Path.basename(file["filename"]),
                      "root" => file["filename"] |> Path.basename() |> Path.rootname() |> String.upcase(),
                      "applicant_id" => to_string(metadata.applicant_id),
                      "category" => to_string(metadata.category)
                    }]

                  {:error, _reason} ->
                    []
                end
              end)

            checklist_items =
              Enum.flat_map(applicants, fn applicant ->
                applicant_id = dispatch.(dispatch, :normalize_entity_id, [applicant["applicant_id"]])
                applicant_documents = Enum.filter(document_evidence, &(&1["applicant_id"] == applicant_id))

                matching_documents = fn tokens ->
                  Enum.filter(applicant_documents, fn document ->
                    Enum.any?(tokens, &String.contains?(document["root"], &1))
                  end)
                end

                required = [
                  {"Identity", "PAN card", ["PAN"], "Upload PAN for this applicant"},
                  {"Identity", "Officially Valid Document", ["AADHAAR", "AADHAR", "PASSPORT", "VOTER", "DRIVING_LICENSE", "DRIVING_LICENCE", "DL_"], "Upload an OVD for this applicant"},
                  {"Identity", "Photograph", ["PHOTO", "PHOTOGRAPH"], "Upload this applicant's photograph"}
                ]

                mandatory_items =
                  Enum.map(required, fn {section, requirement, tokens, next_step} ->
                    evidence = matching_documents.(tokens)
                    %{
                      "applicant_id" => applicant_id,
                      "section" => section,
                      "requirement" => requirement,
                      "severity" => "MANDATORY",
                      "status" => if(evidence == [], do: "MISSING", else: "AVAILABLE"),
                      "coverage" => "Applicant #{applicant_id}",
                      "evidence" => evidence |> Enum.map(& &1["name"]) |> Enum.join(", ") |> case do
                        "" -> "No matching upload"
                        value -> value
                      end,
                      "next_step" => if(evidence == [], do: next_step, else: "No action")
                    }
                  end)

                advisory_items =
                  Enum.map([
                    {"Income", "GST return evidence", ["GST"], "Upload GST evidence if available for this applicant"},
                    {"Income", "ITR evidence", ["ITR"], "Upload ITR evidence if available for this applicant"},
                    {"Banking", "Bank statement evidence", ["BANK_STATEMENT"], "Upload bank statement evidence if available for this applicant"}
                  ], fn {section, requirement, tokens, next_step} ->
                    evidence = matching_documents.(tokens)
                    %{
                      "applicant_id" => applicant_id,
                      "section" => section,
                      "requirement" => requirement,
                      "severity" => "ADVISORY",
                      "status" => if(evidence == [], do: "REVIEW", else: "AVAILABLE"),
                      "coverage" => "Applicant #{applicant_id}",
                      "evidence" => evidence |> Enum.map(& &1["name"]) |> Enum.join(", ") |> case do
                        "" -> "No matching upload"
                        value -> value
                      end,
                      "next_step" => if(evidence == [], do: next_step, else: "No action")
                    }
                  end)

                mandatory_items ++ advisory_items
              end)

            mandatory_missing = Enum.filter(checklist_items, &(&1["severity"] == "MANDATORY" and &1["status"] == "MISSING"))
            review_items = Enum.filter(checklist_items, &(&1["status"] == "REVIEW"))

            decision =
              cond do
                applicants == [] -> "REVIEW_REQUIRED"
                mandatory_missing != [] -> "CANNOT_PROCEED"
                review_items != [] -> "REVIEW_REQUIRED"
                true -> "READY_FOR_VALIDATION"
              end

            %{
              "scope" => "new_applicants_only",
              "decision" => decision,
              "new_applicant_count" => length(applicants),
              "passed_count" => Enum.count(checklist_items, &(&1["status"] == "AVAILABLE")),
              "mandatory_missing_count" => length(mandatory_missing),
              "review_count" => length(review_items),
              "items" => checklist_items
            }

          # ── entity construction ───────────────────────────────────────────────────

          {:build_new_entities, [applicants, documents]} ->
            Enum.reduce_while(applicants, {:ok, [], [], []}, fn applicant,
                                                               {:ok, entities, ids, skipped} ->
              applicant_id =
                dispatch.(dispatch, :normalize_entity_id, [applicant["applicant_id"]])

              entity = dispatch.(dispatch, :person_sole_proprietorship, [applicant])

              case dispatch.(dispatch, :materialize_new_documents, [
                     entity,
                     documents,
                     applicant_id
                   ]) do
                {:ok, entity, entity_skipped} ->
                  {:cont,
                   {:ok, entities ++ [entity], ids ++ [applicant_id], skipped ++ entity_skipped}}

                {:error, reason} ->
                  {:halt, {:error, reason}}
              end
            end)

          {:insert_new_entities, [application, entities]} ->
            payload =
              dispatch.(dispatch, :strip_internal_attachment_keys, [
                %{"sole_proprietorships" => entities}
              ])

            try do
              # VERIFY V1: this must APPEND to the application's existing entities.
              Dash.NetworkUtils.update_version(application.id)
              current = Dash.Applications.get_application!(application.id)
              Dash.OpenAICaller.insert_juice_to_db(payload, application.id)
              Dash.Extractor.Attachments.register(current, payload)
              :ok
            rescue
              error ->
                {:error,
                 %{"error" => Exception.message(error), "application_id" => application.id}}
            end

          # ── stage-3 human review task ─────────────────────────────────────────────
          #
          # One task per run, in "Credit Review and Decision", routed to the maker role.
          # The stub is derived from the applicant ids added, so re-running the same ZIP
          # resolves to the same task instead of creating a second one, while a genuinely
          # different addition gets its own task.
          #
          # Task-creation failure is reported but does NOT fail the run — the applicants
          # are already inserted at this point, and losing the run over a missing task
          # would leave the data in without a way to see what happened.
          {:create_review_task, [application, created_ids]} ->
            stub =
              "ardent_new_applicant_review_" <>
                (created_ids
                 |> Enum.sort()
                 |> Enum.join("_")
                 |> then(&:crypto.hash(:sha256, &1))
                 |> Base.encode16(case: :lower)
                 |> binary_part(0, 12))

            title =
              case length(created_ids) do
                1 -> "Review new applicant from Ardent CRM"
                count -> "Review #{count} new applicants from Ardent CRM"
              end

            task_config = [
              9999,
              stub <> "**",
              title,
              "An Ardent CRM re-export added applicant data to this application. Check every field against the source export, correct anything wrong, then complete this task.",
              "documentation",
              [unquote(ardent_maker_role)],
              [["Ardent — New Applicant Review", unquote(review_task_view_encoded)]],
              [],
              "1d",
              %{task_origin: :events, disable_user_actions: false}
            ]

            try do
              case Dash.Applications.AssignmentManager.ensure_event_task_from_config(
                     task_config,
                     application,
                     unquote(ardent_review_stage)
                   ) do
                {:ok, _task} ->
                  %{"status" => "created", "stub" => stub, "stage" => unquote(ardent_review_stage)}

                other ->
                  %{"status" => "unexpected_result", "stub" => stub, "detail" => inspect(other)}
              end
            rescue
              error -> %{"status" => "failed", "stub" => stub, "error" => Exception.message(error)}
            end

          # ── documents ─────────────────────────────────────────────────────────────

          {:materialize_new_documents, [entity, documents, applicant_id]} ->
            documents
            |> Enum.reduce_while({:ok, [], []}, fn file, {:ok, parsed, skipped} ->
              case dispatch.(dispatch, :parse_document_filename, [file["filename"]]) do
                {:ok, metadata} ->
                  cond do
                    metadata.applicant_id != applicant_id ->
                      {:cont, {:ok, parsed, skipped}}

                    metadata.category != :kyc ->
                      {:cont,
                       {:ok, parsed,
                        skipped ++
                          [
                            %{
                              "filename" => metadata.filename,
                              "applicant_id" => applicant_id,
                              "category" => to_string(metadata.category),
                              "reason" =>
                                "this flow attaches only KYC documents to a new PERSON co-applicant"
                            }
                          ]}}

                    true ->
                      {:cont, {:ok, parsed ++ [{file, metadata}], skipped}}
                  end

                {:error, reason} ->
                  {:halt, {:error, reason}}
              end
            end)
            |> case do
              {:ok, [], skipped} ->
                {:ok, entity, skipped}

              {:ok, parsed, skipped} ->
                parsed
                |> Enum.reduce_while({:ok, []}, fn {file, metadata}, {:ok, acc} ->
                  case Dash.MetaFlows.MaterializedFileUploader.upload(%{
                         "path" => file["path"],
                         "name" => Path.basename(file["filename"])
                       }) do
                    {:ok, attachment} ->
                      document = %{
                        type: dispatch.(dispatch, :document_type, [metadata.filename]),
                        attachment: attachment
                      }

                      {:cont, {:ok, acc ++ [document]}}

                    {:error, reason} ->
                      {:halt,
                       {:error,
                        %{
                          "error" =>
                            "could not upload #{Path.basename(file["filename"])}: #{inspect(reason)}"
                        }}}
                  end
                end)
                |> case do
                  {:ok, uploaded} ->
                    rows = Map.get(entity, "sole_proprietorship_kyc_info", [])

                    rows =
                      dispatch.(dispatch, :merge_document_attachments, [
                        rows,
                        uploaded,
                        "attachments"
                      ])

                    {:ok, Map.put(entity, "sole_proprietorship_kyc_info", rows), skipped}

                  {:error, reason} ->
                    {:error, reason}
                end

              {:error, reason} ->
                {:error, reason}
            end

          # Same merge semantics as the create flow: attach into the existing row for a
          # document_type when one exists, rather than appending a second row.
          {:merge_document_attachments, [kyc_rows, documents, attachment_key]} ->
            documents
            |> Enum.group_by(& &1.type, & &1.attachment)
            |> Enum.reduce(kyc_rows, fn {document_type, attachments}, rows ->
              attachments = Map.new(attachments, &{&1["s3_path"], &1})

              case Enum.find_index(rows, &(&1["document_type"] == document_type)) do
                nil ->
                  rows ++ [%{"document_type" => document_type, attachment_key => attachments}]

                index ->
                  List.update_at(rows, index, fn row ->
                    Map.update(row, attachment_key, attachments, &Map.merge(&1 || %{}, attachments))
                  end)
              end
            end)

          {:parse_document_filename, [filename]} ->
            basename = Path.basename(filename)
            root = basename |> Path.rootname() |> String.upcase()

            cond do
              String.starts_with?(root, "BANK_STATEMENT_") ->
                case Regex.run(~r/^BANK_STATEMENT_(\d+)_/, root, capture: :all_but_first) do
                  [applicant_id] ->
                    {:ok,
                     %{
                       filename: basename,
                       category: :bank_statement,
                       applicant_id: applicant_id
                     }}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid bank statement filename",
                       "filename" => basename,
                       "expected" =>
                         "BANK_STATEMENT_ApplicantId_BankAccountId_SequenceNumber.FileExtension"
                     }}
                end

              String.starts_with?(root, "GST_") and
                  not String.starts_with?(root, "GST_CERTIFICATE_") ->
                case Regex.run(~r/^GST_(\d+)_/, root, capture: :all_but_first) do
                  [applicant_id] ->
                    {:ok,
                     %{filename: basename, category: :gst_return, applicant_id: applicant_id}}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid GST document filename",
                       "filename" => basename,
                       "expected" =>
                         "GST_ApplicantId_GSTIN_FinancialYear_Month_SequenceNumber.FileExtension"
                     }}
                end

              String.starts_with?(root, "ITR_") ->
                case Regex.run(~r/^ITR_(\d+)_/, root, capture: :all_but_first) do
                  [applicant_id] ->
                    {:ok, %{filename: basename, category: :itr, applicant_id: applicant_id}}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid ITR document filename",
                       "filename" => basename,
                       "expected" => "ITR_ApplicantId_FinancialYear_SequenceNumber.FileExtension"
                     }}
                end

              true ->
                case Regex.run(~r/^(.+)_(\d+)_(\d+)$/, root, capture: :all_but_first) do
                  [_document_type, applicant_id, _sequence] ->
                    {:ok, %{filename: basename, category: :kyc, applicant_id: applicant_id}}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid general document filename",
                       "filename" => basename,
                       "expected" => "DocumentType_ApplicantId_SequenceNumber.FileExtension"
                     }}
                end
            end

          # Same vocabulary as the create flow. Do not trim this list — a shorter one
          # files documents under different types than the create path does.
          {:document_type, [filename]} ->
            name = filename |> Path.basename() |> Path.rootname() |> String.upcase()

            cond do
              String.contains?(name, "PAN") -> "PAN"
              String.contains?(name, "AADHAAR") -> "Aadhar"
              String.contains?(name, "DRIVING_LICENSE") -> "Driving License"
              String.contains?(name, "GST") -> "GST"
              String.contains?(name, "BANK_STATEMENT") -> "Bank Passbook"
              String.contains?(name, "INCORPORATION") -> "CIN"
              String.contains?(name, "MOA") or String.contains?(name, "AOA") -> "MOA-AOA"
              true -> "Other Affidavit"
            end

          # ── PERSON mapping, identical to the create flow ──────────────────────────

          {:person_sole_proprietorship, [co_applicant]} ->
            personal = Map.get(co_applicant, "personal") || %{}

            %{
              "__source_applicant_id" =>
                dispatch.(dispatch, :normalize_entity_id, [co_applicant["applicant_id"]]),
              "name" => dispatch.(dispatch, :join_name, [personal]),
              "email" => personal["email"],
              "mobile_number" => personal["mobile"],
              "dob" => personal["dob"],
              "gender" => dispatch.(dispatch, :title_case, [personal["gender"]]),
              "marital_status" => personal["marital_status"],
              "applicant_type" =>
                dispatch.(dispatch, :applicant_type, [co_applicant["applicant_type"]]),
              "udfd" =>
                dispatch.(dispatch, :udf, [
                  %{
                    "Source Applicant ID" => co_applicant["applicant_id"],
                    "Source Applicant Category" => co_applicant["applicant_category"],
                    "Share Percentage" => personal["share_percentage"],
                    "Is Financial Applicant" => personal["is_financial_applicant"],
                    # Stamps the record for the stage-3 review task. Both keys survive
                    # strip_unmapped_ids (neither underscores to something ending in _id).
                    "Ardent Applicant Ref" => co_applicant["applicant_id"],
                    "Ardent Review Status" => "Pending Review",
                    "Ardent Added On" => Date.utc_today() |> Date.to_iso8601()
                  }
                ]),
              "current_address" =>
                dispatch.(dispatch, :person_address, [List.first(personal["addresses"] || [])]),
              "permanent_address" =>
                dispatch.(dispatch, :person_address, [List.first(personal["addresses"] || [])]),
              "sole_proprietorship_kyc_info" =>
                [
                  dispatch.(dispatch, :kyc, [
                    personal["primary_id_type"],
                    personal["primary_id_value"],
                    "lead"
                  ]),
                  dispatch.(dispatch, :kyc, [
                    personal["secondary_id_type"],
                    personal["secondary_id_value"],
                    "lead"
                  ])
                ]
                |> Enum.reject(&is_nil/1)
            }

          {:person_address, [nil]} ->
            %{}

          {:person_address, [address]} ->
            %{
              "address" => address["address_line"],
              "landmark" => address["landmark"],
              "city" => address["city"],
              "state" => address["state"],
              "pincode" => address["pincode"],
              "udfd" =>
                dispatch.(dispatch, :udf, [
                  %{
                    "Source Address ID" => address["address_id"],
                    "Address Type" => address["address_type"],
                    "Locality" => address["locality"]
                  }
                ])
            }

          {:kyc, [_type, value, _source]} when value in [nil, ""] ->
            nil

          {:kyc, [type, value, source]} ->
            %{
              "document_type" => type,
              "document_uid" => value,
              "udfd" => dispatch.(dispatch, :udf, [%{"Source" => source}])
            }

          {:applicant_type, ["CO_APPLICANT"]} ->
            "Co-Applicant"

          {:applicant_type, ["GUARANTOR"]} ->
            "Guarantor"

          {:applicant_type, [_type]} ->
            "Applicant"

          {:join_name, [person]} ->
            [person["first_name"], person["middle_name"], person["last_name"]]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" ")

          {:normalize_entity_id, [value]} when value in [nil, "", 0, "0"] ->
            nil

          {:normalize_entity_id, [value]} ->
            value
            |> to_string()
            |> String.trim()
            |> case do
              "" -> nil
              entity_id -> entity_id
            end

          {:title_case, [value]} when is_binary(value) ->
            value |> String.downcase() |> String.capitalize()

          {:title_case, [value]} ->
            value

          # ── udf pipeline, copied verbatim from the create flow ───────────────────
          # Do not simplify this to `{:udf, [map]} -> map`. The create flow compacts,
          # strips id-like keys and humanizes labels. A plain passthrough writes udfd
          # that does not match any existing record on the application.

          {:udf, [map]} ->
            dispatch.(dispatch, :humanize_udf_value, [
              dispatch.(dispatch, :compact, [dispatch.(dispatch, :strip_unmapped_ids, [map])])
            ])

          {:compact, [map]} ->
            Map.reject(map, fn {_key, value} -> value in [nil, "", %{}, []] end)

          {:strip_unmapped_ids, [value]} when is_list(value) ->
            Enum.map(value, fn child -> dispatch.(dispatch, :strip_unmapped_ids, [child]) end)

          {:strip_unmapped_ids, [value]} when is_map(value) ->
            value
            |> Enum.reject(fn {key, _child} -> dispatch.(dispatch, :unmapped_id_key?, [key]) end)
            |> Map.new(fn {key, child} ->
              {key, dispatch.(dispatch, :strip_unmapped_ids, [child])}
            end)

          {:strip_unmapped_ids, [value]} ->
            value

          {:unmapped_id_key?, [key]} ->
            normalized = key |> to_string() |> Macro.underscore()

            normalized in ["id", "ids", "uid", "uuid"] or
              String.ends_with?(normalized, ["_id", "_ids", "_uid", "_uuid"])

          {:humanize_udf_value, [value]} when is_list(value) ->
            Enum.map(value, fn child -> dispatch.(dispatch, :humanize_udf_value, [child]) end)

          {:humanize_udf_value, [value]} when is_map(value) ->
            Map.new(value, fn {key, child} ->
              {dispatch.(dispatch, :humanize_udf_label, [to_string(key)]),
               dispatch.(dispatch, :humanize_udf_value, [child])}
            end)

          {:humanize_udf_value, [value]} ->
            value

          {:humanize_udf_label, [label]} ->
            if String.match?(label, ~r/^[A-Z0-9 ]+$/) do
              label
            else
              label
              |> Macro.underscore()
              |> String.replace("_", " ")
              |> String.split(" ", trim: true)
              |> Enum.map_join(" ", fn word ->
                dispatch.(dispatch, :humanize_udf_word, [word])
              end)
            end

          {:humanize_udf_word, [word]}
          when word in [
                 "abb",
                 "ai",
                 "cam",
                 "dob",
                 "emi",
                 "gst",
                 "gstin",
                 "id",
                 "ifsc",
                 "itr",
                 "pan",
                 "zip"
               ] ->
            String.upcase(word)

          {:humanize_udf_word, [word]} ->
            String.capitalize(word)

          # ── internal key stripping, same as the create flow ──────────────────────

          {:strip_internal_attachment_keys, [value]} when is_list(value) ->
            Enum.map(value, fn child ->
              dispatch.(dispatch, :strip_internal_attachment_keys, [child])
            end)

          {:strip_internal_attachment_keys, [value]} when is_map(value) ->
            value
            |> Enum.reject(fn {key, _child} -> String.starts_with?(to_string(key), "__") end)
            |> Map.new(fn {key, child} ->
              {key, dispatch.(dispatch, :strip_internal_attachment_keys, [child])}
            end)

          {:strip_internal_attachment_keys, [value]} ->
            value

          # ── cleanup, same guard as the create flow ───────────────────────────────

          {:cleanup, [%{"workspace" => workspace}]} when is_binary(workspace) ->
            root = Path.expand(Path.join(System.tmp_dir!(), "dash_zip_package"))
            expanded = Path.expand(workspace)

            if String.starts_with?(expanded <> "/", root <> "/") do
              File.rm_rf(expanded)
            end

            :ok

          {:cleanup, [_package]} ->
            :ok

          {:cleanup_run, [run_id]} when is_binary(run_id) ->
            dispatch.(dispatch, :cleanup, [
              %{"workspace" => Path.join([System.tmp_dir!(), "dash_zip_package", run_id])}
            ])

          {:cleanup_run, [_run_id]} ->
            :ok
        end
      end

      dispatch.(dispatch, :import, [materialized_inputs, product_id, run_id, mode])
    end
  end

inputs = [
  [
    :form,
    "ardent_crm_zip",
    "Ardent CRM Zip",
    [
      ["files", "Ardent CRM Zip", "files"]
    ]
  ]
]

roles = [
  ["viewer", ["view"]],
  ["operator", ["view", "create", "edit", "pause", "resume", "cancel", "retry"]]
]

approval_form_ast =
  quote do
    fn _inputs, step_results, current_user, saved_item, ctx ->
      workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
      run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)
      allowed? = Dash.MetaFlows.user_can_meta_flow?(current_user, run.meta_flow_id, :create)
      result = Map.get(step_results, "add_applicants") || %{}
      checklist = Map.get(result, "applicant_checklist") || %{}
      rows =
        checklist
        |> Map.get("items", [])
        |> Enum.map(fn item ->
          [item["applicant_id"], item["section"], item["requirement"], item["status"], item["evidence"], item["next_step"]]
        end)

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
            Enum.map([{"Approve & Add Applicant", "Approve"}, {"Reject", "Reject"}], fn {label, decision} ->
              [
                "live_component",
                %{
                  module: DashWeb.Components.ActionButtonComponent,
                  id: "new-applicant-approval-#{ctx.run_id}-#{decision}",
                  label: label,
                  data: %{"decision" => decision},
                  fun: fn data, _application, _user -> {:saved, data} end
                }
              ]
            end)
          else
            [["text", "A user with permission to create MetaFlow runs must review this applicant."]]
          end

        {:waiting,
         [
           "layout",
           "Review new applicant go/no-go checklist",
           [
             "multi",
             [
               ["text", "Decision: #{Map.get(checklist, "decision", "NOT ASSESSED")}"],
               ["text", "Scope: new applicants only"],
               ["text", "Mandatory missing: #{Map.get(checklist, "mandatory_missing_count", 0)}"],
               [
                 "table",
                 [
                   "Applicant evidence checklist",
                   [["Applicant ID", "Section", "Requirement", "Status", "Evidence", "Next step"] | rows]
                 ]
               ]
             ] ++ actions
           ]
         ],
         %{"status" => "waiting"}}
      end
    end
  end

approval_form_encoded = approval_form_ast |> :erlang.term_to_binary() |> Base.encode64()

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
           get_in(state, ["steps", "applicant_checklist", "result"]) ||
             get_in(state, ["steps", "add_applicants", "result"])}
        else
          {:pending, %{"status" => run["status"]}}
        end
      end
    end
  ]
]

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, _workflow_state, _application ->
      product_id = unquote(ardent_product_id)
      importer = unquote(importer_function_ast)

      render = fn result ->
        application_id = Map.get(result, "application_id")
        applicant_checklist = Map.get(result, "applicant_checklist") || %{}

        checklist_rows =
          applicant_checklist
          |> Map.get("items", [])
          |> Enum.map(fn item ->
            [
              item["applicant_id"],
              item["section"],
              item["requirement"],
              item["status"],
              item["evidence"],
              item["next_step"]
            ]
          end)

        # diagnostics live at the top level on the error path and nested under
        # "diagnostics" on the success path, so look in both.
        diag = fn key -> get_in(result, ["diagnostics", key]) end

        [
          "list",
          [
            "Ardent CRM — Add Applicant",
            [
              ["Status", Map.get(result, "status") || "failed"],
              [
                "Application",
                if(application_id,
                  do: [
                    "button_link",
                    application_id,
                    "/products/#{product_id}/applications/#{application_id}"
                  ],
                  else: "n/a"
                )
              ],
              ["Lender unique ID", Map.get(result, "lender_unique_id") || ""],
              ["Stored entities seen", Map.get(result, "entities_found") || diag.("entities_found") || 0],
              ["Collections", inspect(Map.get(result, "collections") || diag.("collections") || %{})],
              ["udfd keys seen", Enum.join(Map.get(result, "udfd_keys_seen") || diag.("udfd_keys_seen") || [], ", ")],
              ["KYC types seen", Enum.join(Map.get(result, "kyc_document_types_seen") || diag.("kyc_document_types_seen") || [], ", ")],
              ["Stored identifiers", Enum.join(Map.get(result, "stored_identifiers", []), ", ")],
              ["Newly added", Map.get(result, "new_applicant_count") || 0],
              ["Added IDs", Enum.join(Map.get(result, "created_applicant_ids", []), ", ")],
              ["Review task", inspect(Map.get(result, "review_task") || "not created")],
              ["Applicant checklist", Map.get(applicant_checklist, "decision") || "not assessed"],
              ["Checklist scope", Map.get(applicant_checklist, "scope") || "new_applicants_only"],
              ["Mandatory missing", Map.get(applicant_checklist, "mandatory_missing_count") || 0],
              ["Checklist items", ["table", ["New Applicant Go/No-Go Checklist", [["Applicant ID", "Section", "Requirement", "Status", "Evidence", "Next step"] | checklist_rows]]]],
              ["Error", Map.get(result, "error") || ""]
            ]
          ]
        ]
      end

      checklist_render = fn result ->
        applicant_checklist = Map.get(result, "applicant_checklist") || %{}

        checklist_rows =
          applicant_checklist
          |> Map.get("items", [])
          |> Enum.map(fn item ->
            [
              item["applicant_id"],
              item["section"],
              item["requirement"],
              item["status"],
              item["evidence"],
              item["next_step"]
            ]
          end)

        [
          "layout",
          "New Applicant Go/No-Go Checklist",
          [
            "multi",
            [
              ["text", "Decision: #{Map.get(applicant_checklist, "decision", "NOT ASSESSED")}"],
              ["text", "Scope: new applicants only"],
              ["text", "Mandatory missing: #{Map.get(applicant_checklist, "mandatory_missing_count", 0)}"],
              [
                "table",
                [
                  "Applicant evidence checklist",
                  [["Applicant ID", "Section", "Requirement", "Status", "Evidence", "Next step"] | checklist_rows]
                ]
              ],
              ["text", Map.get(result, "message") || "No applicant was added by this step."]
            ]
          ]
        ]
      end

      [
        [
          [
            "add_applicants",
            "Add missing applicants to existing application",
            [[]],
            fn wi, _step_results, _message, ctx ->
              case importer.(wi, product_id, ctx.run_id, :preview) do
                {:ok, result} -> {:ok, Map.put(result, "render_component", render.(result))}
                {:error, reason} -> {:failed, Map.put(reason, "render_component", render.(reason))}
              end
            end
          ],
          [
            "applicant_checklist",
            "Review new applicant go/no-go checklist",
            [["add_applicants"]],
            fn wi, step_results, message, ctx ->
              result = Map.fetch!(step_results, "add_applicants")
              decision = if is_map(message), do: Map.get(message, "form_result"), else: nil

              cond do
                is_map(decision) and decision["decision"] == "Reject" ->
                  {:ok,
                   result
                   |> Map.put("status", "rejected")
                   |> Map.put("message", "new applicant addition was rejected; no applicants were added")
                   |> Map.put("render_component", checklist_render.(result))}

                is_map(decision) and decision["decision"] == "Approve" ->
                  approved_result = importer.(wi, product_id, ctx.run_id, :commit)

                  case approved_result do
                    {:ok, committed} ->
                      {:ok,
                       committed
                       |> Map.put("status", "completed")
                       |> Map.put("message", "new applicant addition approved and completed")
                       |> Map.put("render_component", render.(committed))}

                    {:error, reason} ->
                      {:failed, Map.put(reason, "render_component", render.(reason))}
                  end

                true ->
                  {:waiting, ["form", unquote(approval_form_encoded)], %{"status" => "waiting"}}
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
