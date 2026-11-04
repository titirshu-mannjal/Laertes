# MetaFlow: import one Ardent CRM application package from an uploaded zip.

# CONFIRMED 17-Sep-2026 (see ardent_add_one_applicant_meta_flow_v2.exs V3) via a
# runtime dump against application 31dba3a1: the live product_id is
# "b9122d04-1d30-4e24-93e0-a81e4c6b7203". "04df355a-..." was for another
# product or environment — do not use it here.
ardent_product_id = "b9122d04-1d30-4e24-93e0-a81e4c6b7203"

# Second stage of this product (confirmed from UBL_udc.exs stages list:
# Application Creation -> Data Validation -> Credit Review and Decision ->
# Sanction and Disbursal -> Post-Disbursal and PDD). The checklist task is
# stamped in as order 0, ahead of validate_crm_data** (bumped to order 1).
ardent_data_validation_stage = "Data Validation"
ardent_maker_role = "maker:role:ubl_maker"

# The view reads the checklist back off application.udfd rather than closing
# over the import-time case_pack_summary, because this AST is compiled once
# and reused every time the task is opened — same pattern as the stage-3
# review task in ardent_add_one_applicant_meta_flow_v2.exs.
case_pack_review_view_ast =
  quote do
    fn application, _user ->
      case_pack_summary =
        (Map.get(application, :udfd) || Map.get(application, "udfd") || %{})
        |> Map.get("Case Pack Checklist", %{})

      rows =
        case_pack_summary
        |> Map.get("items", [])
        |> Enum.map(fn item ->
          [
            item["section"],
            item["requirement"],
            item["coverage"],
            item["evidence"],
            item["status"],
            item["next_step"]
          ]
        end)

      get2 = fn map, atom_key, string_key ->
        Map.get(map, atom_key) || Map.get(map, string_key)
      end

      as_list = fn
        list when is_list(list) -> list
        map when is_map(map) -> [map]
        _ -> []
      end

      as_map = fn
        map when is_map(map) -> map
        [map | _] when is_map(map) -> map
        _ -> %{}
      end

      entity_sets = [
        {"Company", "company", "companies", "Company"},
        {"Partnership Firm", "partnership_firm", "partnership_firms", "PartnershipFirm"},
        {"Sole Proprietorship", "sole_proprietorship", "sole_proprietorships", "SoleProprietorship"}
      ]
      |> Enum.flat_map(fn {label, prefix, collection_key, namespace} ->
        application
        |> get2.(String.to_atom(collection_key), collection_key)
        |> as_list.()
        |> Enum.map(&{label, prefix, namespace, &1})
      end)

      section_form_table = fn entity, prefix, namespace, title, assoc, module_name, edit_key, extra_assigns ->
        entity_id = get2.(entity, :id, "id")
        entity_name = get2.(entity, :name, "name") || title
        records = entity |> get2.(String.to_atom(assoc), assoc) |> as_list.()
        module = Module.concat(["DashWeb", namespace, module_name, "FormComponent"])
        module_assigns = Map.merge(%{
          :application_id => get2.(application, :id, "id"),
          String.to_atom(prefix <> "_id") => entity_id,
          String.to_atom(prefix <> "_name") => entity_name
        }, extra_assigns)

        if Code.ensure_loaded?(module) do
          ["table_form", %{
            title: title <> " — " <> entity_name,
            records: records,
            row_id: fn record ->
              (get2.(record, :id, "id") || to_string(System.unique_integer([:positive]))) |> to_string()
            end,
            columns: [
              %{label: "Record", render: fn record ->
                get2.(record, :document_type, "document_type") ||
                  get2.(record, :business_name, "business_name") ||
                  get2.(record, :bank_name, "bank_name") ||
                  get2.(record, :financial_year, "financial_year") || "Open form"
              end},
              Dash.Applications.Helpers.Tasks.AttachmentHelpers.column(assoc)
            ],
            form: %{
              action_form: [
                target_module: module,
                inner_id: "case-pack-" <> assoc <> "-" <> to_string(entity_id || :new),
                layout_key: assoc,
                module_assigns: module_assigns
              ],
              on_new: fn _ctx -> %{action: :new, module_assigns: module_assigns} end,
              on_edit: fn record, _ctx ->
                %{action: :edit, module_assigns: Map.put(module_assigns, edit_key, record)}
              end
            }
          }]
        else
          ["text", title <> " form is unavailable for " <> entity_name]
        end
      end

      case_pack_sections = [
        {"KYC", fn {_, prefix, namespace, entity} ->
          assoc = prefix <> "_kyc_info"
          section_form_table.(entity, prefix, namespace, "KYC documents", assoc, "KycInfoLive", :kyc_info, %{})
        end},
        {"Business / Premises", fn {_, prefix, namespace, entity} ->
          assoc = prefix <> "_business_info"
          section_form_table.(entity, prefix, namespace, "Business information", assoc, "BusinessInfoLive", :business_info, %{})
        end},
        {"Banking", fn {_, prefix, namespace, entity} ->
          financial = get2.(entity, String.to_atom(prefix <> "_financial_info"), prefix <> "_financial_info") |> as_map.()
          financial_id = get2.(financial, :id, "id")
          assoc = prefix <> "_bank_accounts"
          records = financial |> get2.(String.to_atom(assoc), assoc) |> as_list.()
          module_name = if prefix == "company", do: "CompanyBankAccountLive", else: "PartnershipFirmBankAccountLive"
          if prefix == "sole_proprietorship", do: section_form_table.(entity, prefix, namespace, "Bank accounts", assoc, "SoleProprietorshipBankAccountLive", :sole_proprietorship_bank_account, %{sole_proprietorship_financial_info_id: financial_id}),
            else: section_form_table.(Map.put(entity, String.to_atom(assoc), records), prefix, namespace, "Bank accounts", assoc, module_name, String.to_atom(prefix <> "_bank_account"), %{String.to_atom(prefix <> "_financial_info_id") => financial_id})
        end},
        {"Income", fn {_, prefix, namespace, entity} ->
          financial = get2.(entity, String.to_atom(prefix <> "_financial_info"), prefix <> "_financial_info") |> as_map.()
          financial_id = get2.(financial, :id, "id")
          assoc = prefix <> "_itr_and_financials"
          records = financial |> get2.(String.to_atom(assoc), assoc) |> as_list.()
          module_name = case prefix do
            "company" -> "CompanyITRAndFinancialsLive"
            "partnership_firm" -> "PartnershipFirmITRAndFinancialLive"
            _ -> "SoleProprietorshipITRAndFinancialsLive"
          end
          itr_form = section_form_table.(Map.put(entity, String.to_atom(assoc), records), prefix, namespace, "ITR and financial statements", assoc, module_name, String.to_atom(assoc), %{String.to_atom(prefix <> "_financial_info_id") => financial_id})
          gst = get2.(financial, String.to_atom(prefix <> "_gst"), prefix <> "_gst") |> as_map.()
          gst_id = get2.(gst, :id, "id")
          gst_assoc = prefix <> "_gst_returns"
          gst_records = gst |> get2.(String.to_atom(gst_assoc), gst_assoc) |> as_list.()
          gst_module = case prefix do
            "company" -> "CompanyGSTReturnLive"
            "partnership_firm" -> "PartnershipFirmGSTReturnLive"
            _ -> "SoleProprietorshipGSTReturnLive"
          end
          gst_form = section_form_table.(Map.put(entity, String.to_atom(gst_assoc), gst_records), prefix, namespace, "GST returns", gst_assoc, gst_module, String.to_atom(prefix <> "_gst_return"), %{String.to_atom(prefix <> "_financial_info_id") => financial_id, String.to_atom(prefix <> "_gst_id") => gst_id})
          ["multi", [itr_form, gst_form]]
        end}
      ]

      section_form_tabs = Enum.map(case_pack_sections, fn {label, render_form} ->
        entity_forms = Enum.map(entity_sets, fn entity_set ->
          {entity_label, _prefix, _namespace, entity} = entity_set
          {get2.(entity, :name, "name") || entity_label, render_form.(entity_set)}
        end)
        content = case entity_forms do
          [] -> ["text", "No borrower records available."]
          [{_, single}] -> single
          many -> ["multi", Enum.flat_map(many, fn {entity_name, form} -> [["text", entity_name], form] end)]
        end
        [String.downcase(label), ["text", label], content]
      end)

      application_id = get2.(application, :id, "id")
      product = get2.(application, :product, "product")
      application_form = ["table_form", %{
        title: "Application record",
        records: [application],
        row_id: fn _ -> to_string(application_id || :new) end,
        columns: [
          %{label: "Primary borrower", render: fn record -> get2.(record, :primary_borrower, "primary_borrower") || "—" end},
          Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("application")
        ],
        form: %{
          action_form: [
            target_module: DashWeb.ProductApplicationLive.FormComponent,
            inner_id: "case-pack-application-" <> to_string(application_id || :new),
            layout_key: "application",
            module_assigns: %{application_id: application_id, product: product}
          ],
          on_edit: fn record, _ctx ->
            %{action: :edit, module_assigns: %{application_id: application_id, application: record, product: product}}
          end
        }
      }]
      section_form_tabs = [["application", ["text", "Application"], application_form] | section_form_tabs]

      summary_text =
        "#{Map.get(case_pack_summary, "decision", "NOT ASSESSED")} · " <>
          "Mandatory missing: #{Map.get(case_pack_summary, "mandatory_missing_count", 0)} · " <>
          "Needs review: #{Map.get(case_pack_summary, "review_count", 0)} · " <>
          "Sources received: #{Map.get(case_pack_summary, "source_received_count", 0)}/#{Map.get(case_pack_summary, "source_expected_count", 0)}"

      [
        [
          "case-pack-checklist",
          ["text", "Case Pack Checklist — #{Map.get(case_pack_summary, "decision", "NOT ASSESSED")}"],
          [
            "tabs",
            [
              [
                "checklist",
                ["text", "Checklist"],
                [
                  "multi",
                  [
                    ["text", summary_text],
                    [
                      "table",
                      [
                        "Case Pack Validation",
                        [["Section", "Requirement", "Coverage evaluated", "Evidence found", "Status", "Required action"] | rows]
                      ]
                    ]
                  ]
                ]
              ]
              | section_form_tabs
            ]
          ]
        ]
      ]
    end
  end

case_pack_review_view_encoded = case_pack_review_view_ast |> Macro.to_string() |> Base.encode64()

importer_function_ast =
  quote do
    fn materialized_inputs, product_id, run_id ->
      dispatch = fn dispatch, function_name, arguments ->
        case {function_name, arguments} do
          {:import, [materialized_inputs, product_id, run_id]} ->
            try do
              with {:ok, package} <-
                     Dash.MetaFlows.Extensions.ZipPackage.inspect(materialized_inputs,
                       run_id: run_id,
                       zip_path: ["ardent_crm_zip", "files"],
                       extract_dir: "ardent-crm-import"
                     ),
                   {:ok, source_document} <- dispatch.(dispatch, :parse_source_document, [package]),
                   :ok <- dispatch.(dispatch, :validate_product_id, [product_id]),
                   {:ok, case_pack_summary} <-
                     dispatch.(dispatch, :assess_case_pack, [source_document]),
                   {:ok, application_attrs, payload} <-
                     dispatch.(dispatch, :map, [source_document, product_id]),
                   application_attrs =
                     Map.update(
                       application_attrs,
                       "udfd",
                       %{"Case Pack Checklist" => case_pack_summary},
                       &Map.put(&1, "Case Pack Checklist", case_pack_summary)
                     ),
                   :ok <- dispatch.(dispatch, :reject_existing_application, [application_attrs]),
                   {:ok, payload} <-
                     dispatch.(dispatch, :materialize_documents, [payload, source_document]),
                   {:ok, application} <- dispatch.(dispatch, :create_application, [application_attrs]),
                   :ok <- dispatch.(dispatch, :insert_payload, [application, payload]) do
                dispatch.(dispatch, :cleanup, [package])

                # Application is created archived (see application_attrs) —
                # the approval_gate step is what activates it. The checklist
                # is also surfaced as the first Data Validation task so a
                # maker sees it whether or not they're the one approving.
                review_task =
                  dispatch.(dispatch, :create_case_pack_review_task, [
                    application,
                    case_pack_summary
                  ])

                {:ok,
                 %{
                   "status" => "pending_review",
                   "application_id" => application.id,
                   "lender_unique_id" => application.lender_unique_id,
                   "source_files" => source_document["source_files"],
                   "workspace" => package["workspace"],
                   "case_pack_summary" => case_pack_summary,
                   "review_task" => review_task
                 }}
              else
                {:error, _reason} = error ->
                  dispatch.(dispatch, :cleanup_run, [run_id])
                  error
              end
            rescue
              error -> {:error, %{"error" => Exception.message(error)}}
            catch
              kind, reason -> {:error, %{"error" => inspect({kind, reason})}}
            after
              dispatch.(dispatch, :cleanup_run, [run_id])
            end

          {:parse, [materialized_inputs, run_id]} ->
            try do
              with {:ok, package} <-
                     Dash.MetaFlows.Extensions.ZipPackage.inspect(materialized_inputs,
                       run_id: run_id,
                       zip_path: ["ardent_crm_zip", "files"],
                       extract_dir: "ardent-crm-import"
                     ),
                   {:ok, source_document} <- dispatch.(dispatch, :parse_source_document, [package]) do
                {:ok, source_document}
              end
            after
              dispatch.(dispatch, :cleanup_run, [run_id])
            end

          {:parse_source_document, [%{"files" => files}]} ->
            json_files =
              Enum.filter(files, fn file ->
                filename = file["filename"]
                basename = Path.basename(filename)

                String.ends_with?(filename, ".json") and not String.starts_with?(basename, ".") and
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

                not String.ends_with?(filename, ".json") and not String.starts_with?(basename, ".") and
                  "documents" in Path.split(filename) and "__MACOSX" not in Path.split(filename)
              end)

            missing =
              # GST and ITR JSON exports are optional. When absent, the
              # case-pack checklist reports the missing source and the
              # mapper keeps the corresponding financial sections empty.
              [
                "lead-data.json",
                "bank_statement.json",
                "bureau_integration.json",
                "Balance Sheet.json",
                "P&L Statement.json",
                "Financial Ratios.json"
              ] -- Map.keys(sources)

            if missing == [] do
              source_document = %{
                "schema_version" => 1,
                "documents" => documents,
                "source_files" => Enum.sort(Map.keys(source_file_aliases)),
                "source_file_aliases" => source_file_aliases,
                "sources" => sources
              }

              with :ok <- dispatch.(dispatch, :validate_source_entities, [source_document]),
                   :ok <- dispatch.(dispatch, :validate_document_filenames, [source_document]) do
                {:ok, source_document}
              end
            else
              {:error, %{"error" => "missing required JSON files", "missing_files" => missing}}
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

          {:validate_source_entities, [%{"sources" => sources}]} ->
            lead_entity_ids = dispatch.(dispatch, :lead_entity_ids, [sources])
            references = dispatch.(dispatch, :source_entity_references, [sources])

            unknown_references =
              Enum.reject(references, &MapSet.member?(lead_entity_ids, &1["entity_id"]))

            cond do
              MapSet.size(lead_entity_ids) == 0 ->
                {:error,
                 %{
                   "error" => "lead-data.json does not contain any entity IDs",
                   "validation_stage" => "source_consolidation",
                   "entity_reference_policy" => "entity_id_only"
                 }}

              unknown_references != [] ->
                {:error,
                 %{
                   "error" => "ZIP contains entity references not present in lead-data.json",
                   "validation_stage" => "source_consolidation",
                   "entity_reference_policy" => "entity_id_only",
                   "lead_entity_ids" => lead_entity_ids |> MapSet.to_list() |> Enum.sort(),
                   "unknown_entity_ids" =>
                     unknown_references |> Enum.map(& &1["entity_id"]) |> Enum.uniq() |> Enum.sort(),
                   "unknown_entity_references" => unknown_references
                 }}

              true ->
                :ok
            end

          {:validate_source_entities, [_source_document]} ->
            {:error,
             %{
               "error" => "consolidated source document is missing decoded JSON sources",
               "validation_stage" => "source_consolidation"
             }}

          {:validate_document_filenames,
           [%{"documents" => documents, "sources" => sources} = source_document]} ->
            lead_entity_ids = dispatch.(dispatch, :lead_entity_ids, [sources])

            documents
            |> Enum.reduce_while(:ok, fn file, :ok ->
              filename = file["filename"]

              case dispatch.(dispatch, :parse_document_filename, [filename]) do
                {:error, reason} ->
                  {:halt, {:error, reason}}

                {:ok, metadata} ->
                  folder_id = dispatch.(dispatch, :document_folder_id, [filename])

                  cond do
                    not MapSet.member?(lead_entity_ids, metadata.applicant_id) ->
                      {:halt,
                       {:error,
                        %{
                          "error" => "document applicant ID is not present in lead-data.json",
                          "validation_stage" => "source_consolidation",
                          "filename" => Path.basename(filename),
                          "filename_applicant_id" => metadata.applicant_id
                        }}}

                    is_nil(folder_id) ->
                      {:halt,
                       {:error,
                        %{
                          "error" => "document folder must end with ApplicantId",
                          "validation_stage" => "source_consolidation",
                          "filename" => filename
                        }}}

                    folder_id != metadata.applicant_id ->
                      {:halt,
                       {:error,
                        %{
                          "error" =>
                            "document folder ApplicantId does not match filename ApplicantId",
                          "validation_stage" => "source_consolidation",
                          "filename" => filename,
                          "folder_applicant_id" => folder_id,
                          "filename_applicant_id" => metadata.applicant_id
                        }}}

                    true ->
                      {:cont, :ok}
                  end
              end
            end)

          {:validate_document_filenames, [_source_document]} ->
            {:error,
             %{
               "error" => "consolidated source document is missing documents or decoded JSON sources",
               "validation_stage" => "source_consolidation"
             }}

          # Login-pack completeness is intentionally assessed after the ZIP's
          # structural checks but before any application is created. It relies
          # only on filenames already accepted by parse_document_filename/1;
          # it does not replace the downstream eligibility BRE.
          {:assess_case_pack,
           [%{"documents" => documents, "sources" => sources} = source_document]} ->
            document_evidence =
              Enum.flat_map(documents, fn file ->
                case dispatch.(dispatch, :parse_document_filename, [file["filename"]]) do
                  {:ok, metadata} ->
                    [
                      %{
                        "name" => Path.basename(file["filename"]),
                        "root" => file["filename"] |> Path.basename() |> Path.rootname() |> String.upcase(),
                        "applicant_id" => to_string(metadata.applicant_id),
                        "category" => to_string(metadata.category),
                        "financial_year" => Map.get(metadata, :financial_year),
                        "month" => Map.get(metadata, :month)
                      }
                    ]

                  {:error, _reason} ->
                    []
                end
              end)

            lead = get_in(sources, ["lead-data.json", "result"]) || %{}
            application = Map.get(lead, "application") || %{}
            primary = Map.get(lead, "primary") || %{}
            co_applicants = Map.get(lead, "co_applicant") || []
            business = Map.get(primary, "business") || %{}
            loan_info = List.first(application["loan_info"] || []) || %{}
            sourcing_channel = dispatch.(dispatch, :sourcing_channel, [application])
            loan_amount = dispatch.(dispatch, :money, [application["loan_amount"] || loan_info["loan_amount"]])
            tenure = dispatch.(dispatch, :integer, [loan_info["tenor"]])
            vintage = dispatch.(dispatch, :optional_numeric, [business["business_vintage"]])
            entity_kind =
              dispatch.(dispatch, :entity_kind, [
                business["entity_type"] || get_in(lead, ["application", "entity_type"])
              ])

            required_party_ids =
              [primary | List.wrap(co_applicants)]
              |> Enum.map(& &1["applicant_id"])
              |> Enum.reject(&(&1 in [nil, ""]))
              |> Enum.map(&to_string/1)
              |> Enum.uniq()

            matching_documents = fn tokens ->
              Enum.filter(document_evidence, fn document ->
                Enum.any?(tokens, &String.contains?(document["root"], &1))
              end)
            end

            source_has_data? = fn source_name ->
              source = Map.get(sources, source_name, %{})
              value = Map.get(source, "result", source)
              value not in [nil, "", [], %{}]
            end

            source_evidence = fn source_name ->
              source_file_aliases = Map.get(source_document, "source_file_aliases", %{})

              source_file_aliases
              |> Enum.find_value(source_name, fn {original_name, canonical_name} ->
                if canonical_name == source_name, do: original_name
              end)
            end

            bureau_score =
              sources
              |> get_in(["bureau_integration.json", "result"])
              |> List.wrap()
              |> Enum.find_value(fn record ->
                record = dispatch.(dispatch, :map_or_empty, [record])
                bureau_data = get_in(record, ["bureau_details", "bureau_data"]) || %{}
                response_score = get_in(bureau_data, ["response_data", "data", "data", "scoreList", Access.at(0), "score"])
                dispatch.(dispatch, :integer, [bureau_data["credit_score"] || response_score])
              end)

            gst_turnover =
              sources
              |> Map.get("gst-data.json", %{})
              |> Map.get("monthly_rows", [])
              |> List.wrap()
              |> Enum.map(fn row -> dispatch.(dispatch, :money, [row["turnover"]]) end)
              |> case do
                values when length(values) >= 12 ->
                  if Enum.all?(values, &is_number/1), do: Enum.sum(values), else: nil

                _ -> nil
              end

            mandatory = [
              {"KYC", "PAN card", ["PAN"], "All required parties", "Upload PAN for every uncovered party"},
              {"KYC", "Officially Valid Document", ["AADHAAR", "AADHAR", "PASSPORT", "VOTER", "DRIVING_LICENSE", "DRIVING_LICENCE", "DL_"], "All required parties", "Upload an OVD for every uncovered party"},
              {"KYC", "Photograph", ["PHOTO", "PHOTOGRAPH"], "Business and required signatories", "Upload business and signatory photographs"},
              {"Application", "Signed loan application form", ["LOAN_APPLICATION", "APPLICATION_FORM", "LAF"], "Signed and dated application", "Upload the signed and dated loan application form"},
              {"Business Registration", "Business registration proof", ["UDYAM", "GST_CERTIFICATE", "GSTIN", "INCORPORATION", "SHOP", "TRADE_LICENSE", "TRADE_LICENCE", "ROC"], "One valid registration proof", "Upload a valid registration proof"},
              {"Premises", "Ownership or rental proof", ["SALE_DEED", "ELECTRICITY", "EB_BILL", "LAND_RECORD", "MUNICIPAL", "TAX_BILL", "RENT", "LEASE"], "Declared business premise", "Upload ownership, lease, or accepted premise proof"},
              {"Banking", "Business bank statement", ["BANK_STATEMENT"], "Business account statement package", "Confirm the statement covers the declared business account"}
            ]

            mandatory =
              case entity_kind do
                :partnership_firm ->
                  mandatory ++ [{"Constitution", "Partnership deed", ["PARTNERSHIP_DEED"], "Partnership constitution", "Upload the partnership deed"}]

                :company ->
                  mandatory ++ [{"Constitution", "Company constitutional documents", ["MOA", "AOA", "INCORPORATION", "CERTIFICATE_OF_INCORPORATION"], "MOA/AOA/COI", "Upload the MOA, AOA, and certificate of incorporation"}]

                _ ->
                  mandatory
              end

            mandatory_items =
              Enum.map(mandatory, fn {section, requirement, tokens, coverage, next_step} ->
                evidence = matching_documents.(tokens)
                evidence_names = evidence |> Enum.map(& &1["name"]) |> Enum.join(", ")
                covered_party_ids = evidence |> Enum.map(& &1["applicant_id"]) |> Enum.uniq()

                status =
                  cond do
                    evidence == [] -> "MISSING"
                    section == "KYC" and required_party_ids != [] and
                        Enum.sort(covered_party_ids) != Enum.sort(required_party_ids) -> "PARTIAL"
                    true -> "AVAILABLE"
                  end

                %{
                  "section" => section,
                  "requirement" => requirement,
                  "severity" => "MANDATORY",
                  "status" => status,
                  "coverage" =>
                    if(section == "KYC" and required_party_ids != [],
                      do: "#{length(covered_party_ids)}/#{length(required_party_ids)} required parties",
                      else: coverage
                    ),
                  "evidence" => if(evidence_names == "", do: "No matching upload", else: evidence_names),
                  "next_step" => if(status == "AVAILABLE", do: "No action", else: next_step),
                  "expected" => coverage
                }
              end)

            gst_rows = Map.get(Map.get(sources, "gst-data.json", %{}), "monthly_rows", []) |> List.wrap()
            itr_years = Map.get(Map.get(sources, "itr-data.json", %{}), "years", []) |> List.wrap()
            gst_documents = Enum.filter(document_evidence, &(&1["category"] == "gst_return"))
            itr_documents = Enum.filter(document_evidence, &(&1["category"] == "itr"))

            advisory_items = [
              %{
                "section" => "Income",
                "requirement" => "ITR history",
                "severity" => "ADVISORY",
                "status" =>
                  cond do
                    not source_has_data?.("itr-data.json") -> "MISSING"
                    length(itr_years) < 2 or length(itr_documents) < 2 -> "REVIEW"
                    true -> "AVAILABLE"
                  end,
                "coverage" => "#{length(itr_years)} ITR years in JSON; #{length(itr_documents)} ITR PDFs",
                "evidence" => "#{source_evidence.("itr-data.json")}; #{itr_documents |> Enum.map(& &1["name"]) |> Enum.join(", ")}",
                "next_step" => "Confirm the analytical ITR source or upload evidence for each required year",
                "expected" => "Two years of ITR, if available at login"
              },
              %{
                "section" => "Income",
                "requirement" => "GST return history",
                "severity" => "ADVISORY",
                "status" =>
                  cond do
                    not source_has_data?.("gst-data.json") -> "MISSING"
                    length(gst_rows) < 12 or length(gst_documents) < 12 -> "REVIEW"
                    true -> "AVAILABLE"
                  end,
                "coverage" => "#{length(gst_rows)} GST months in JSON; #{length(gst_documents)} GST PDFs",
                "evidence" => "#{source_evidence.("gst-data.json")}; #{gst_documents |> Enum.map(& &1["name"]) |> Enum.join(", ")}",
                "next_step" => "Confirm the analytical GST source or upload remaining monthly return evidence",
                "expected" => "Twelve months of GST returns, if available at login"
              },
              %{
                "section" => "Income",
                "requirement" => "Financial statements",
                "severity" => "ADVISORY",
                "status" =>
                  if(source_has_data?.("Balance Sheet.json") and source_has_data?.("P&L Statement.json"),
                    do: "AVAILABLE",
                    else: "MISSING"
                  ),
                "coverage" => "Balance sheet and profit-and-loss data",
                "evidence" => "#{source_evidence.("Balance Sheet.json")}; #{source_evidence.("P&L Statement.json")}",
                "next_step" => "Upload or confirm audited financial statements where required",
                "expected" => "Audited financials, if available at login"
              }
            ]

            # Only rules that can be decided from the CRM payload are gated
            # here. The Credit Assessment BRE remains authoritative for DPD,
            # repayment conduct, ECS, CMR, enquiries and all manual evidence.
            policy_items =
              if sourcing_channel == "Kerela" do
                policy_item = fn requirement, status, expected ->
                  %{
                    "section" => "Kerala Policy",
                    "requirement" => requirement,
                    "severity" => "POLICY",
                    "status" => status,
                    "coverage" => "CRM data evaluated",
                    "evidence" => "Imported CRM and analytical sources",
                    "next_step" => if(status == "PASS", do: "No action", else: "Review in Credit Assessment"),
                    "expected" => expected
                  }
                end

                required_vintage = if is_number(loan_amount) and loan_amount > 2_000_000, do: 5, else: 3

                [
                  policy_item.(
                    "Exposure band",
                    cond do
                      not is_number(loan_amount) -> "REVIEW"
                      loan_amount >= 1_000_000 and loan_amount <= 10_000_000 -> "PASS"
                      true -> "NO_GO"
                    end,
                    "₹10 lakh to ₹100 lakh"
                  ),
                  policy_item.(
                    "Tenure",
                    cond do
                      not is_number(tenure) -> "REVIEW"
                      tenure >= 6 and tenure <= 36 -> "PASS"
                      true -> "NO_GO"
                    end,
                    "6 to 36 months"
                  ),
                  policy_item.(
                    "Minimum turnover",
                    cond do
                      not is_number(gst_turnover) -> "REVIEW"
                      gst_turnover >= 60_000_000 -> "PASS"
                      true -> "NO_GO"
                    end,
                    "₹6 crore from twelve complete GST turnover rows"
                  ),
                  policy_item.(
                    "Business vintage",
                    cond do
                      not is_number(vintage) -> "REVIEW"
                      vintage >= required_vintage -> "PASS"
                      vintage >= 1 -> "REVIEW"
                      true -> "NO_GO"
                    end,
                    "#{required_vintage} years at this loan amount; a 1-year exception requires the existing deviation route"
                  ),
                  policy_item.(
                    "Consumer CIBIL",
                    cond do
                      is_nil(bureau_score) -> "REVIEW"
                      bureau_score in [-1, 0] or bureau_score >= 650 -> "PASS"
                      bureau_score >= 600 -> "REVIEW"
                      true -> "NO_GO"
                    end,
                    "650 or 0/-1; 600–649 requires the existing deviation route"
                  ),
                  policy_item.(
                    "DPD, repayment-track and ECS evidence",
                    "REVIEW",
                    "Credit Assessment BRE checks no DPD (or cleared/closed + NOC + MD approval), 0 EMI bounces in latest 3M, max 1 in 6M, and non-deteriorating ECS returns"
                  )
                ]
              else
                []
              end

            items = mandatory_items ++ advisory_items ++ policy_items
            mandatory_missing = Enum.filter(items, &(&1["severity"] == "MANDATORY" and &1["status"] == "MISSING"))
            advisory_missing = Enum.filter(items, &(&1["severity"] == "ADVISORY" and &1["status"] == "MISSING"))
            policy_no_go = Enum.filter(items, &(&1["severity"] == "POLICY" and &1["status"] == "NO_GO"))
            review_items = Enum.filter(items, &(&1["status"] in ["PARTIAL", "REVIEW"]))

            decision =
              cond do
                mandatory_missing != [] or policy_no_go != [] -> "CANNOT_PROCEED"
                review_items != [] -> "REVIEW_REQUIRED"
                true -> "READY_FOR_VALIDATION"
              end

            {:ok,
             %{
               "decision" => decision,
               "passed_count" => Enum.count(items, &(&1["status"] in ["PASS", "AVAILABLE"])),
               "missing_count" => length(mandatory_missing) + length(policy_no_go),
               "mandatory_missing_count" => length(mandatory_missing),
               "review_count" => length(review_items),
               "advisory_count" => length(advisory_missing),
               "source_received_count" => map_size(sources),
               "source_expected_count" => 8,
               "items" => items
             }}

          {:assess_case_pack, [_source_document]} ->
            {:error, %{"error" => "case-pack assessment requires decoded sources and documents"}}

          # One task per import, in Data Validation, order 0, ahead of
          # validate_crm_data** (bumped to order 1 in UBL_udc.exs). The
          # checklist is advisory only — task-creation failure is reported
          # but does NOT fail the run, matching create_review_task in
          # ardent_add_one_applicant_meta_flow_v2.exs, since the application
          # is already created at this point.
          {:create_case_pack_review_task, [application, case_pack_summary]} ->
            decision = Map.get(case_pack_summary, "decision", "NOT ASSESSED")

            task_config = [
              0,
              "ardent_case_pack_checklist**",
              "Case Pack Checklist — #{decision}",
              "Evidence and coverage checklist for the CRM-imported case pack. Resolve mandatory gaps before proceeding with data validation.",
              "documentation",
              [unquote(ardent_maker_role)],
              [["Case Pack Checklist", unquote(case_pack_review_view_encoded)]],
              [],
              "1d",
              %{task_origin: :events, disable_user_actions: false}
            ]

            try do
              case Dash.Applications.AssignmentManager.ensure_event_task_from_config(
                     task_config,
                     application,
                     unquote(ardent_data_validation_stage)
                   ) do
                {:ok, _task} ->
                  %{"status" => "created", "decision" => decision}

                other ->
                  %{"status" => "unexpected_result", "detail" => inspect(other)}
              end
            rescue
              error -> %{"status" => "failed", "error" => Exception.message(error)}
            end

          {:lead_entity_ids, [sources]} ->
            lead =
              dispatch.(dispatch, :map_or_empty, [sources |> get_in(["lead-data.json", "result"])])

            primary = Map.get(lead, "primary") || %{}
            co_applicants = Map.get(lead, "co_applicant") || []

            [primary | List.wrap(co_applicants)]
            |> Enum.flat_map(fn argument_1 ->
              dispatch.(dispatch, :applicant_entity_ids, [argument_1])
            end)
            |> Enum.reduce(MapSet.new(), fn entity_id, ids -> MapSet.put(ids, entity_id) end)

          {:applicant_entity_ids, [applicant]} when is_map(applicant) ->
            shareholder_ids =
              applicant
              |> get_in(["business", "shareholders"])
              |> List.wrap()
              |> Enum.flat_map(fn shareholder ->
                shareholder = dispatch.(dispatch, :map_or_empty, [shareholder])

                [
                  shareholder["shareholder_id"],
                  shareholder["applicant_id"],
                  shareholder["person_id"]
                ]
              end)

            ([
               applicant["applicant_id"],
               get_in(applicant, ["business", "business_id"]),
               get_in(applicant, ["personal", "person_id"])
             ] ++ shareholder_ids)
            |> Enum.map(fn argument_1 -> dispatch.(dispatch, :normalize_entity_id, [argument_1]) end)
            |> Enum.reject(&is_nil/1)

          {:applicant_entity_ids, [_applicant]} ->
            []

          {:source_entity_references, [sources]} ->
            dispatch.(dispatch, :bank_references, [sources]) ++
              dispatch.(dispatch, :bureau_references, [sources]) ++
              dispatch.(dispatch, :statement_references, [sources, "Balance Sheet.json"]) ++
              dispatch.(dispatch, :statement_references, [sources, "P&L Statement.json"]) ++
              dispatch.(dispatch, :statement_references, [sources, "Financial Ratios.json"])

          {:bank_references, [sources]} ->
            sources
            |> get_in(["bank_statement.json", "result"])
            |> List.wrap()
            |> Enum.with_index()
            |> Enum.flat_map(fn {record, record_index} ->
              record = dispatch.(dispatch, :map_or_empty, [record])

              record_reference =
                dispatch.(dispatch, :entity_reference, [
                  "bank_statement.json",
                  "$.result[#{record_index}].applicant_id",
                  record["applicant_id"]
                ])

              analysis_references =
                record
                |> Map.get("bank_accounts", [])
                |> List.wrap()
                |> Enum.with_index()
                |> Enum.flat_map(fn {account, account_index} ->
                  account = dispatch.(dispatch, :map_or_empty, [account])

                  analysis =
                    dispatch.(dispatch, :map_or_empty, [account |> Map.get("bank_statement_analysis")])

                  path =
                    "$.result[#{record_index}].bank_accounts[#{account_index}].bank_statement_analysis"

                  [
                    dispatch.(dispatch, :entity_reference, [
                      "bank_statement.json",
                      "#{path}.entity_id",
                      analysis["entity_id"]
                    ]),
                    dispatch.(dispatch, :entity_reference, [
                      "bank_statement.json",
                      "#{path}.person_id",
                      analysis["person_id"]
                    ])
                  ]
                end)

              [record_reference | analysis_references] |> Enum.reject(&is_nil/1)
            end)

          {:bureau_references, [sources]} ->
            sources
            |> get_in(["bureau_integration.json", "result"])
            |> List.wrap()
            |> Enum.with_index()
            |> Enum.flat_map(fn {record, record_index} ->
              record = dispatch.(dispatch, :map_or_empty, [record])

              bureau_data =
                dispatch.(dispatch, :map_or_empty, [
                  record |> get_in(["bureau_details", "bureau_data"])
                ])

              path = "$.result[#{record_index}].bureau_details.bureau_data"

              [
                dispatch.(dispatch, :entity_reference, [
                  "bureau_integration.json",
                  "$.result[#{record_index}].applicant_id",
                  record["applicant_id"]
                ]),
                dispatch.(dispatch, :entity_reference, [
                  "bureau_integration.json",
                  "#{path}.entity_id",
                  bureau_data["entity_id"]
                ]),
                dispatch.(dispatch, :entity_reference, [
                  "bureau_integration.json",
                  "#{path}.person_id",
                  bureau_data["person_id"]
                ])
              ]
              |> Enum.reject(&is_nil/1)
            end)

          {:statement_references, [sources, filename]} ->
            sources
            |> get_in([filename, "result"])
            |> List.wrap()
            |> Enum.with_index()
            |> Enum.map(fn {record, record_index} ->
              record = dispatch.(dispatch, :map_or_empty, [record])

              dispatch.(dispatch, :entity_reference, [
                filename,
                "$.result[#{record_index}].applicant_id",
                record["applicant_id"]
              ])
            end)
            |> Enum.reject(&is_nil/1)

          {:entity_reference, [source_file, source_path, value]} ->
            case dispatch.(dispatch, :normalize_entity_id, [value]) do
              nil ->
                nil

              entity_id ->
                %{
                  "source_file" => source_file,
                  "source_path" => source_path,
                  "entity_id" => entity_id
                }
            end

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

          {:map_or_empty, [value]} when is_map(value) ->
            value

          {:map_or_empty, [_value]} ->
            %{}

          {:map, [source_document, product_id]} ->
            with :ok <- dispatch.(dispatch, :validate_source_entities, [source_document]),
                 :ok <- dispatch.(dispatch, :validate_product_id, [product_id]),
                 :ok <- dispatch.(dispatch, :validate_primary_entity_type, [source_document]) do
              dispatch.(dispatch, :map_source_document, [source_document, product_id])
            end

          {:map_source_document, [%{"sources" => sources}, product_id]} ->
            lead = get_in(sources, ["lead-data.json", "result"]) || %{}
            application = Map.get(lead, "application", %{})
            primary = Map.get(lead, "primary", %{})
            business = Map.get(primary, "business") || %{}
            co_applicants = Map.get(lead, "co_applicant") || []
            bank = get_in(sources, ["bank_statement.json", "result"]) || []
            bureau = get_in(sources, ["bureau_integration.json", "result"]) || []
            gst = Map.get(sources, "gst-data.json", %{})
            itr = Map.get(sources, "itr-data.json", %{})
            balance_sheets = get_in(sources, ["Balance Sheet.json", "result"]) || []
            profit_and_loss = get_in(sources, ["P&L Statement.json", "result"]) || []
            ratios = get_in(sources, ["Financial Ratios.json", "result"]) || []
            lender_unique_id = application["application_code"] || Ecto.UUID.generate()

            entity_kind =
              dispatch.(dispatch, :entity_kind, [
                business["entity_type"] || application["entity_type"]
              ])

            primary_shareholder =
              if entity_kind == :sole_proprietorship do
                business
                |> Map.get("shareholders", [])
                |> List.wrap()
                |> List.first()
                |> Kernel.||(%{})
              else
                %{}
              end

            primary_person_fields =
              if entity_kind == :sole_proprietorship do
                %{
                  "name" =>
                    primary_shareholder["name"] ||
                      application["contact_name"] ||
                      application["applicant_name"],
                  "email" => primary_shareholder["email"] || application["email"],
                  "mobile_number" => primary_shareholder["mobile"] || application["mobile"],
                  "dob" =>
                    case primary_shareholder["dob"] do
                      "0001-01-01" -> nil
                      value -> value
                    end,
                  "gender" => dispatch.(dispatch, :title_case, [primary_shareholder["gender"]]),
                  "current_address" =>
                    dispatch.(dispatch, :person_address, [
                      List.first(primary_shareholder["addresses"] || [])
                    ]),
                  "permanent_address" =>
                    dispatch.(dispatch, :person_address, [
                      List.first(primary_shareholder["addresses"] || [])
                    ])
                }
              else
                %{}
              end

            loan_info = List.first(application["loan_info"] || []) || %{}

            application_attrs = %{
              "product_id" => product_id,
              "status" => "Live",
              "priority" => "Medium",
              # Created archived — activated only by the approval_gate step,
              # after a human reviews the case pack checklist. See
              # combined_json_bulk_application_creation.exs for the proven
              # pattern this mirrors.
              "archived" => true,
              "lender_unique_id" => to_string(lender_unique_id),
              "primary_borrower" => application["applicant_name"] || business["legal_name"],
              "primary_borrower_phone_number" => application["mobile"],
              "udfd" =>
                dispatch.(dispatch, :udf, [
                  %{
                    "Import Source" => "Ardent CRM ZIP",
                    "Source Lead ID" => application["lead_id"],
                    "Source Entity Type" => application["entity_type"],
                    "Source Application Status" => application["status_string"],
                    "Sourcing Channel" => dispatch.(dispatch, :sourcing_channel, [application])
                  }
                ])
            }

            entity = Map.merge(%{
              "__source_applicant_id" =>
                dispatch.(dispatch, :normalize_entity_id, [primary["applicant_id"]]),
              "name" => business["legal_name"] || application["applicant_name"],
              "email" => application["email"],
              "mobile_number" => application["mobile"],
              "registration_date" => business["incorporation_date"],
              "applicant_type" => "Applicant",
              "udfd" =>
                dispatch.(dispatch, :udf, [
                  %{
                    "Source Applicant ID" => primary["applicant_id"],
                    "Trade Name" => business["trade_name"],
                    "Entity Type" => business["entity_type"],
                    "Nature of Business" => business["nature_of_business"],
                    "PAN" => business["primary_id_value"],
                    "Business Vintage" => business["business_vintage"]
                  }
                ]),
              "ownership_info" => dispatch.(dispatch, :ownership_info, [business, co_applicants]),
              "company_kyc_info" => dispatch.(dispatch, :company_kyc_info, [business, gst, itr]),
              "company_business_info" => dispatch.(dispatch, :company_business_info, [business]),
              "company_credit_info" => dispatch.(dispatch, :company_credit_info, [bureau]),
              "company_financial_info" => %{
                "udfd" =>
                  dispatch.(dispatch, :udf, [%{"Source Applicant ID" => primary["applicant_id"]}]),
                "company_bank_accounts" => dispatch.(dispatch, :company_bank_accounts, [bank]),
                "company_itr_and_financials" =>
                  dispatch.(dispatch, :company_financials, [
                    itr,
                    profit_and_loss,
                    balance_sheets,
                    ratios
                  ]),
                "company_gst" => dispatch.(dispatch, :company_gst, [gst])
              }
            }, primary_person_fields)

            {entity_collection, routed_entity} =
              dispatch.(dispatch, :route_entity, [entity, entity_kind])

            co_applicant_sole_proprietorships =
              co_applicants
              |> Enum.filter(&(Map.get(&1, "applicant_category") == "PERSON"))
              |> Enum.map(fn argument_1 ->
                dispatch.(dispatch, :person_sole_proprietorship, [argument_1])
              end)

            payload =
              %{
                "loan_requirement" =>
                  dispatch.(dispatch, :compact, [
                    %{
                      "applied_loan_amount" =>
                        dispatch.(dispatch, :money, [
                          application["loan_amount"] || loan_info["loan_amount"]
                        ]),
                      "applied_loan_tenure" => dispatch.(dispatch, :integer, [loan_info["tenor"]]),
                      "applied_loan_interest" =>
                        dispatch.(dispatch, :optional_numeric, [loan_info["rate_of_interest"]]),
                      "end_use" => application["purpose_of_loan"],
                      "udfd" =>
                        dispatch.(dispatch, :udf, [
                          %{
                            "Loan Type Code" => application["loan_type_code"],
                            "Loan Code" => application["loan_code"],
                            "Source Loan Information" => application["loan_info"]
                          }
                        ])
                    }
                  ])
              }
              |> Map.put(entity_collection, [routed_entity])
              |> Map.update(
                "sole_proprietorships",
                co_applicant_sole_proprietorships,
                &(&1 ++ co_applicant_sole_proprietorships)
              )

            {:ok, application_attrs, payload}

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
                    "Is Financial Applicant" => personal["is_financial_applicant"]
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

          {:applicant_type, ["CO_APPLICANT"]} ->
            "Co-Applicant"

          {:applicant_type, ["GUARANTOR"]} ->
            "Guarantor"

          {:applicant_type, [_type]} ->
            "Applicant"

          {:ownership_info, [business, co_applicants]} ->
            shareholders = Map.get(business, "shareholders") || []

            owners =
              if shareholders == [] do
                Enum.map(co_applicants, &Map.get(&1, "personal", %{}))
              else
                shareholders
              end

            owners
            |> Enum.reject(&(&1 in [nil, %{}]))
            |> Enum.uniq_by(fn argument_1 -> dispatch.(dispatch, :owner_identity, [argument_1]) end)
            |> Enum.map(fn owner ->
              %{
                "name" => owner["name"] || dispatch.(dispatch, :join_name, [owner]),
                "share_in_profit" => owner["share_percentage"],
                "owner_type" => "Director",
                "udfd" =>
                  dispatch.(dispatch, :udf, [
                    %{
                      "Source Person ID" => owner["person_id"] || owner["shareholder_id"],
                      "PAN" => owner["primary_id_value"],
                      "Mobile Number" => owner["mobile"],
                      "Email" => owner["email"],
                      "Gender" => owner["gender"],
                      "Date of Birth" => owner["dob"],
                      "Addresses" => owner["addresses"]
                    }
                  ])
              }
            end)

          {:company_kyc_info, [business, gst, itr]} ->
            entity = Map.get(itr, "entity", %{})

            business_kyc = [
              dispatch.(dispatch, :kyc, [
                "PAN",
                business["primary_id_value"] || gst["pan"] || entity["pan"],
                "lead/gst/itr"
              ]),
              dispatch.(dispatch, :kyc, [
                "GSTIN",
                entity["gstin"] || dispatch.(dispatch, :first_gstin, [gst]),
                "gst/itr"
              ]),
              dispatch.(dispatch, :kyc, ["CIN", entity["cin"], "itr"])
            ]

            shareholder_kyc =
              if dispatch.(dispatch, :entity_kind, [business["entity_type"]]) == :sole_proprietorship do
                shareholder =
                  business
                  |> Map.get("shareholders", [])
                  |> List.wrap()
                  |> List.first()
                  |> Kernel.||(%{})

                [
                  dispatch.(dispatch, :kyc, [shareholder["primary_id_type"], shareholder["primary_id_value"], "lead/shareholder"]),
                  dispatch.(dispatch, :kyc, [shareholder["secondary_id_type"], shareholder["secondary_id_value"], "lead/shareholder"])
                ]
              else
                []
              end

            (business_kyc ++ shareholder_kyc)
            |> Enum.reject(&is_nil/1)
            |> Enum.uniq_by(fn kyc -> {kyc["document_type"], kyc["document_uid"]} end)

          {:kyc, [_type, value, _source]} when value in [nil, ""] ->
            nil

          {:kyc, [type, value, source]} ->
            %{
              "document_type" => type,
              "document_uid" => value,
              "udfd" => dispatch.(dispatch, :udf, [%{"Source" => source}])
            }

          {:company_business_info, [business]} ->
            addresses =
              (Map.get(business, "addresses") || [])
              |> Enum.map(fn address ->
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
              end)

            [
              %{
                "business_name" => business["trade_name"] || business["legal_name"],
                "nature_of_business" => business["nature_of_business"],
                "years_in_business" => business["business_vintage"],
                "company_office_address" => addresses,
                "udfd" =>
                  dispatch.(dispatch, :udf, [
                    %{
                      "Source Business ID" => business["business_id"],
                      "Industry Type Name" => business["industry_type_name"],
                      "Industry Product Name" => business["industry_product_name"]
                    }
                  ])
              }
            ]

          {:company_credit_info, [bureau]} ->
            Enum.map(bureau, fn record ->
              bureau_data = get_in(record, ["bureau_details", "bureau_data"]) || %{}
              computed = Map.get(bureau_data, "computed_data") || %{}
              individual_information = Map.get(computed, "individual_information") || %{}
              accounts = Map.get(computed, "accounts") || []

              response_score =
                get_in(bureau_data, [
                  "response_data",
                  "data",
                  "data",
                  "scoreList",
                  Access.at(0),
                  "score"
                ])

              %{
                "credit_bureau" => "Cibil Commercial (CMR)",
                "credit_score" =>
                  dispatch.(dispatch, :integer, [bureau_data["credit_score"] || response_score]),
                "company_existing_loans" =>
                  Enum.map(accounts, fn argument_1 ->
                    dispatch.(dispatch, :existing_loan, [argument_1])
                  end),
                "udfd" =>
                  dispatch.(dispatch, :udf, [
                    %{
                      "Source Applicant ID" => record["applicant_id"],
                      "Source Applicant Name" => record["applicant_name"],
                      "Total Active Accounts" => record["total_active_accounts"],
                      "Total Closed Accounts" => record["total_closed_accounts"],
                      "Total Outstanding Amount" => record["total_outstanding_amount"],
                      "Computed Summary" => individual_information
                    }
                  ])
              }
            end)

          {:existing_loan, [account]} ->
            %{
              "loan_amount" =>
                dispatch.(dispatch, :money, [
                  account["sanctioned_amount"] || account["disbursed_amount"]
                ]),
              "loan_type" => account["loan_type"],
              "interest_rate" => dispatch.(dispatch, :optional_numeric, [account["interest_rate"]]),
              "lender_name" => account["lender_name"],
              "loan_start_date" =>
                dispatch.(dispatch, :indian_date, [
                  account["opened_date"] || account["disbursed_date"]
                ]),
              "loan_closed_date" => dispatch.(dispatch, :indian_date, [account["closed_date"]]),
              "loan_status" => String.downcase(to_string(account["status"] || "")),
              "monthly_obligations" => to_string(account["installment_amount"] || ""),
              "outstanding_amount" =>
                dispatch.(dispatch, :money, [account["current_balance_amount"]]),
              "overdue" => dispatch.(dispatch, :money, [account["overdue_amount"]]),
              "ownership_type" => account["ownership_type"],
              "udfd" =>
                dispatch.(dispatch, :udf, [
                  %{
                    "Payment History" => account["account_payment_history"],
                    "Repayment Tenure" => account["repayment_tenure"] || account["term_duration"],
                    "Term Frequency" => account["term_frequency"],
                    "Written Off Amount" => account["writen_off_amount"],
                    "Settlement Amount" => account["settlement_amount"]
                  }
                ])
            }

          {:company_bank_accounts, [bank_records]} ->
            bank_records
            |> Enum.flat_map(fn record ->
              record = dispatch.(dispatch, :map_or_empty, [record])

              record
              |> Map.get("bank_accounts", [])
              |> List.wrap()
              |> Enum.map(fn account ->
                account = dispatch.(dispatch, :map_or_empty, [account])

                Map.put(
                  account,
                  "__source_applicant_id",
                  dispatch.(dispatch, :normalize_entity_id, [record["applicant_id"]])
                )
              end)
            end)
            |> Enum.map(fn account ->
              computed = get_in(account, ["bank_statement_analysis", "computed_data"]) || %{}
              details = Map.get(computed, "account_details", %{})
              obligation = Map.get(computed, "obligation", %{})

              inflow_by_month =
                computed
                |> Map.get("month_wise_data_inflow", [])
                |> List.wrap()
                |> Enum.reject(&(&1["month"] in [nil, "", "Total", "Consolidated"]))
                |> Map.new(&{&1["month"], &1})

              outflow_by_month =
                computed
                |> Map.get("month_wise_data_outflow", [])
                |> List.wrap()
                |> Enum.reject(&(&1["month"] in [nil, "", "Total", "Consolidated"]))
                |> Map.new(&{&1["month"], &1})

              banking_analysis_breakdowns =
                computed
                |> Map.get("month_wise_balance_details", [])
                |> List.wrap()
                |> Enum.reject(&(&1["month"] in [nil, "", "Total", "Consolidated"]))
                |> Enum.map(fn balance ->
                  month = balance["month"]
                  inflow = Map.get(inflow_by_month, month, %{})
                  outflow = Map.get(outflow_by_month, month, %{})

                  %{
                    "statement_from" =>
                      dispatch.(dispatch, :bank_month_date, [month, :start]),
                    "statement_to" => dispatch.(dispatch, :bank_month_date, [month, :end]),
                    "average_bank_balance" =>
                      dispatch.(dispatch, :money, [balance["average_bank_balance"]]),
                    "one_eod" =>
                      dispatch.(dispatch, :money, [balance["monthly_opening_balance"]]),
                    "five_eod" => dispatch.(dispatch, :money, [balance["balance_as_on_5th"]]),
                    "ten_eod" => dispatch.(dispatch, :money, [balance["balance_as_on_10th"]]),
                    "fifteen_eod" =>
                      dispatch.(dispatch, :money, [balance["balance_as_on_15th"]]),
                    "twenty_eod" =>
                      dispatch.(dispatch, :money, [balance["balance_as_on_20th"]]),
                    "twenty_five_eod" =>
                      dispatch.(dispatch, :money, [balance["balance_as_on_25th"]]),
                    "last_day_eod" =>
                      dispatch.(dispatch, :money, [balance["monthly_closing_balance"]]),
                    "company_banking_analysis_breakdown_credit" =>
                      dispatch.(dispatch, :compact, [
                        %{
                          "no_of_credit_transactions" =>
                            dispatch.(dispatch, :integer, [
                              inflow["total_count_of_credit_transactions"]
                            ]),
                          "total_credits" =>
                            dispatch.(dispatch, :integer, [inflow["total_credit"]]),
                          "loan_disbursals" =>
                            dispatch.(dispatch, :integer, [inflow["loan_receipt_amount"]]),
                          "non_business_credits" =>
                            dispatch.(dispatch, :integer, [inflow["others_total"]]),
                          "debit_reversals" =>
                            dispatch.(dispatch, :integer, [inflow["total_return"]]),
                          "business_credits" =>
                            dispatch.(dispatch, :money, [inflow["revenue_amount"]]),
                          "credit_from_investments" =>
                            dispatch.(dispatch, :integer, [inflow["investment_income_amount"]]),
                          "interest_earned" =>
                            dispatch.(dispatch, :integer, [
                              inflow["rent_dividend_interest_amount"]
                            ]),
                          "udfd" =>
                            dispatch.(dispatch, :udf, [
                              %{
                                "Credit Count Without Return" =>
                                  inflow["credit_count_without_return"],
                                "Total Credit Without Return" =>
                                  inflow["total_credit_without_return"],
                                "Maximum Income" => inflow["maximum_income"],
                                "Return Count" => inflow["return_count"],
                                "Loan Receipt Count" => inflow["loan_receipt_counts"],
                                "Investment Income Count" =>
                                  inflow["investment_income_counts"],
                                "Other Credit Count" => inflow["others_count"],
                                "Cash Back And Tax Refund Count" =>
                                  inflow["cash_back_&_tax_refund_count"],
                                "Cash Back And Tax Refund Amount" =>
                                  inflow["cash_back_&_tax_refund_amount"],
                                "Rent Dividend And Interest Count" =>
                                  inflow["rent_dividend_interest_count"]
                              }
                            ])
                        }
                      ]),
                    "company_banking_analysis_breakdown_debit" =>
                      dispatch.(dispatch, :compact, [
                        %{
                          "no_of_debit_transactions" =>
                            dispatch.(dispatch, :integer, [outflow["debit_count"]]),
                          "total_debits" =>
                            dispatch.(dispatch, :integer, [outflow["total_debits"]]),
                          "loan_repayments_or_emis" =>
                            dispatch.(dispatch, :integer, [outflow["emi_payment_amount"]]),
                          "debit_for_investments" =>
                            dispatch.(dispatch, :integer, [outflow["investment_made_amount"]]),
                          "udfd" =>
                            dispatch.(dispatch, :udf, [
                              %{
                                "Maximum Monthly Expense" =>
                                  outflow["month_maximum_expenses"],
                                "EMI Payment Count" => outflow["emi_payment_count"],
                                "GST Payment Count" => outflow["gst_payment_count"],
                                "GST Payment Amount" => outflow["gst_payment_amount"],
                                "Investment Made Count" =>
                                  outflow["investment_made_count"],
                                "Other Debit Count" => outflow["total_count_of_others"],
                                "Other Debit Amount" => outflow["others"],
                                "Business Expense Count" =>
                                  outflow["business_expenses_count"],
                                "Business Expense Amount" =>
                                  outflow["business_expenses_amount"],
                                "Insurance Payment Count" =>
                                  outflow["insurance_payment_count"],
                                "Insurance Payment Amount" =>
                                  outflow["insurance_payment_amount"]
                              }
                            ])
                        }
                      ]),
                    "udfd" =>
                      dispatch.(dispatch, :udf, [
                        %{
                          "Month*" => dispatch.(dispatch, :bank_month_name, [month]),
                          "5th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_5th"]]),
                          "10th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_10th"]]),
                          "15th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_15th"]]),
                          "20th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_20th"]]),
                          "25th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_25th"]]),
                          "30th Balance" =>
                            dispatch.(dispatch, :source_number, [
                              balance["monthly_closing_balance"]
                            ]),
                          "7th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_7th"]]),
                          "14th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_14th"]]),
                          "21st Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_21st"]]),
                          "28th Balance" =>
                            dispatch.(dispatch, :source_number, [balance["balance_as_on_28th"]]),
                          "Maximum Balance" => balance["max_balance"],
                          "Minimum Balance" => balance["min_balance"],
                          "All Days ABB" => balance["all_days_abb"],
                          "Average Balance As On 1st 5th 16th 25th" =>
                            balance["average_balance_as_on_1st_5th_16th_25th"]
                        }
                      ])
                  }
                end)

              %{
                "__source_applicant_id" => account["__source_applicant_id"],
                "__source_bank_account_id" =>
                  dispatch.(dispatch, :normalize_entity_id, [account["bank_account_id"]]),
                "account_number" =>
                  dispatch.(dispatch, :first_present, [
                    [account["account_number"], details["account_number"]]
                  ]),
                "account_type" =>
                  dispatch.(dispatch, :title_case, [
                    dispatch.(dispatch, :first_present, [
                      [account["account_type"], details["account_type"]]
                    ])
                  ]),
                "bank_name" =>
                  dispatch.(dispatch, :first_present, [[details["bank_name"], account["bank_name"]]]),
                "account_holder_name" =>
                  dispatch.(dispatch, :first_present, [
                    [account["account_holder_name"], details["account_holder"]]
                  ]),
                "account_balance" => dispatch.(dispatch, :money, [details["closing_balance"]]),
                "company_banking_analysis" => [
                  %{
                    "average_bank_balance" =>
                      dispatch.(dispatch, :money, [obligation["average_monthly_balance"]]),
                    "statement_from" => dispatch.(dispatch, :slash_date, [details["start_date"]]),
                    "statement_to" => dispatch.(dispatch, :slash_date, [details["end_date"]]),
                    "company_banking_analysis_breakdowns" => banking_analysis_breakdowns,
                    "udfd" =>
                      dispatch.(dispatch, :udf, [
                        %{
                          "Source Bank Analysis ID" =>
                            get_in(account, ["bank_statement_analysis", "bank_analysis_id"]),
                          "IFSC Code" => details["ifsc_code"],
                          "Average Monthly Revenue" => obligation["average_monthly_revenue"],
                          "Average Monthly Surplus" => obligation["average_monthly_surplus"],
                          "CAM Sheet" => computed["cam_sheet"],
                          "Summary" => computed["summary"]
                        }
                      ])
                  }
                ],
                "udfd" =>
                  dispatch.(dispatch, :udf, [
                    %{
                      "Source Bank Account ID" => account["bank_account_id"],
                      "IFSC Code" => account["ifsc_code"] || details["ifsc_code"]
                    }
                  ])
              }
            end)
            |> Enum.uniq_by(fn account ->
              account["account_number"] ||
                {dispatch.(dispatch, :normalize_text, [account["bank_name"]]),
                 dispatch.(dispatch, :normalize_text, [account["account_holder_name"]])}
            end)

          {:company_financials, [itr, profit_and_loss, balance_sheets, ratios]} ->
            itr_by_year =
              Map.new(
                Map.get(itr, "years", []),
                &{dispatch.(dispatch, :normalize_year, [&1["financial_year"]]), &1}
              )

            pl_by_year =
              Map.new(
                profit_and_loss,
                &{dispatch.(dispatch, :normalize_year, [&1["financial_year"]]), &1}
              )

            bs_by_year =
              Map.new(
                balance_sheets,
                &{dispatch.(dispatch, :normalize_year, [&1["financial_year"]]), &1}
              )

            ratio_by_year =
              Map.new(ratios, &{dispatch.(dispatch, :normalize_year, [&1["financial_year"]]), &1})

            (Map.keys(itr_by_year) ++
               Map.keys(pl_by_year) ++ Map.keys(bs_by_year) ++ Map.keys(ratio_by_year))
            |> Enum.reject(&is_nil/1)
            |> Enum.uniq()
            |> Enum.sort()
            |> Enum.map(fn year ->
              itr_year = Map.get(itr_by_year, year, %{})
              pl = Map.get(pl_by_year, year, %{})
              bs = Map.get(bs_by_year, year, %{})
              ratios_for_year = Map.get(ratio_by_year, year, %{})
              pl_values = dispatch.(dispatch, :statement_values, [pl])
              bs_values = dispatch.(dispatch, :statement_values, [bs])
              ratio_values = dispatch.(dispatch, :statement_values, [ratios_for_year])
              financials = Map.get(itr_year, "financials", %{})

              dispatch.(dispatch, :compact, [
                %{
                  "financial_year" => year,
                  "assessment_year" => itr_year["assessment_year"],
                  "finance_type" =>
                    if itr_year["is_filed"] do
                      "Audited"
                    else
                      "Unaudited"
                    end,
                  "company_itr" =>
                    dispatch.(dispatch, :compact, [
                      %{
                        "gross_total_income" =>
                          dispatch.(dispatch, :money, [financials["total_income"]]),
                        "profit_or_gain_from_business_or_profession" =>
                          dispatch.(dispatch, :money, [financials["pat"]]),
                        "total_tax_liability" =>
                          dispatch.(dispatch, :money, [financials["total_tax"]]),
                        "itr_form" => get_in(itr_year, ["filing", "itr_form"]),
                        "assessment_year" => itr_year["assessment_year"],
                        "itr_filing_date" =>
                          dispatch.(dispatch, :itr_date, [get_in(itr_year, ["filing", "filing_date"])]),
                        "udfd" => dispatch.(dispatch, :udf, [%{"Source" => itr_year}])
                      }
                    ]),
                  "company_profit_and_loss_account" =>
                    dispatch.(dispatch, :compact, [
                      %{
                        "total_revenue" =>
                          dispatch.(dispatch, :money, [
                            pl_values["TOTAL_INCOME"] || financials["total_income"]
                          ]),
                        "profit_after_tax" =>
                          dispatch.(dispatch, :money, [pl_values["PAT"] || financials["pat"]]),
                        "cash_profit" => dispatch.(dispatch, :money, [pl_values["CASH_PROFITS"]]),
                        "gross_profit_ratio" =>
                          dispatch.(dispatch, :stringify, [ratio_values["GROSS_MARGIN"]]),
                        "net_income_ratio" =>
                          dispatch.(dispatch, :stringify, [ratio_values["NET_MARGIN"]]),
                        "udfd" =>
                          dispatch.(dispatch, :udf, [
                            %{
                              "Statement" => pl,
                              "Financial Ratios" => ratios_for_year,
                              "Values by Code" => pl_values,
                              "Ratios by Code" => ratio_values
                            }
                          ])
                      }
                    ]),
                  "company_balance_sheet" =>
                    dispatch.(dispatch, :compact, [
                      %{
                        "total_assets" => dispatch.(dispatch, :money, [bs_values["TOTAL_ASSETS"]]),
                        "total_liabilities" =>
                          dispatch.(dispatch, :money, [bs_values["TOTAL_LIABILITIES"]]),
                        "total_debt" => dispatch.(dispatch, :money, [bs_values["TOTAL_DEBT"]]),
                        "total_equity" =>
                          dispatch.(dispatch, :money, [bs_values["TANGIBLE_NETWORTH"]]),
                        "total_investments" =>
                          dispatch.(dispatch, :money, [bs_values["INVESTMENTS"]]),
                        "company_equity" =>
                          dispatch.(dispatch, :compact, [
                            %{
                              "share_capital" =>
                                dispatch.(dispatch, :money, [bs_values["EQUITY_SHARE_CAPITAL"]]),
                              "reserves_and_surplus" =>
                                dispatch.(dispatch, :money, [bs_values["RESERVES"]]),
                              "total_equity_and_reserves" =>
                                dispatch.(dispatch, :money, [bs_values["TANGIBLE_NETWORTH"]])
                            }
                          ]),
                        "company_current_asset" =>
                          dispatch.(dispatch, :compact, [
                            %{
                              "cash_and_cash_equivalents" =>
                                dispatch.(dispatch, :money, [bs_values["CASH_BANK_BALANCE"]]),
                              "inventory" => dispatch.(dispatch, :money, [bs_values["INVENTORIES"]]),
                              "other_current_assets" =>
                                dispatch.(dispatch, :money, [bs_values["OTHER_CURRENT_ASSETS"]]),
                              "trade_receivables" =>
                                dispatch.(dispatch, :money, [bs_values["SUNDRY_DEBTORS"]]),
                              "total_current_assets" =>
                                dispatch.(dispatch, :money, [bs_values["TOTAL_CURRENT_ASSETS"]])
                            }
                          ]),
                        "company_current_liabilities" =>
                          dispatch.(dispatch, :compact, [
                            %{
                              "short_term_debt" =>
                                dispatch.(dispatch, :money, [bs_values["SHORT_TERM_DEBT"]]),
                              "short_term_borrowings" =>
                                dispatch.(dispatch, :money, [bs_values["SHORT_TERM_DEBT"]]),
                              "short_term_provision" =>
                                dispatch.(dispatch, :money, [bs_values["PROVISIONS"]]),
                              "trade_payables" =>
                                dispatch.(dispatch, :money, [bs_values["SUNDRY_CREDITORS"]]),
                              "total_current_liabilities" =>
                                dispatch.(dispatch, :money, [bs_values["TOTAL_CURRENT_LIABILITIES"]])
                            }
                          ]),
                        "company_non_current_asset" =>
                          dispatch.(dispatch, :compact, [
                            %{
                              "fixed_assets" =>
                                dispatch.(dispatch, :money, [bs_values["NET_FIXED_ASSET"]]),
                              "tangible_fixed_assets" =>
                                dispatch.(dispatch, :money, [bs_values["NET_FIXED_ASSET"]]),
                              "intangible_assets" =>
                                dispatch.(dispatch, :money, [bs_values["INTAGIBLE_ASSETS"]]),
                              "long_term_loans_and_advances" =>
                                dispatch.(dispatch, :money, [bs_values["LOANS_AND_ADVANCE"]]),
                              "tax_assets" => dispatch.(dispatch, :money, [bs_values["DEFERRED_TAX"]])
                            }
                          ]),
                        "company_non_current_liabilities" =>
                          dispatch.(dispatch, :compact, [
                            %{
                              "long_term_borrowings" =>
                                dispatch.(dispatch, :money, [bs_values["LONG_TERM_DEBT"]])
                            }
                          ]),
                        "udfd" =>
                          dispatch.(dispatch, :udf, [
                            %{"Statement" => bs, "Values by Code" => bs_values}
                          ])
                      }
                    ]),
                  "company_assets" =>
                    dispatch.(dispatch, :statement_rows, [bs, "ASSET", "market_value"]),
                  "company_liabilities" =>
                    dispatch.(dispatch, :statement_rows, [bs, "LIABIL", "value"]),
                  "udfd" =>
                    dispatch.(dispatch, :udf, [%{"ITR Source" => itr_year, "Source Year" => year}])
                }
              ])
            end)

          {:company_gst, [gst]} ->
            gstin = dispatch.(dispatch, :first_gstin, [gst])

            returns =
              Enum.map(Map.get(gst, "monthly_rows", []), fn row ->
                %{
                  "scheme" => "Normal",
                  "gst_return" => "3B",
                  "return_filing_date" => row["filing_date"],
                  "return_period_from" =>
                    dispatch.(dispatch, :month_start, [row["year"], row["month"]]),
                  "return_period_to" => dispatch.(dispatch, :month_end, [row["year"], row["month"]]),
                  "gstin" => row["gstin"] || gstin,
                  "company_gst_analysis" => %{
                    "gross_sales" => dispatch.(dispatch, :money, [row["turnover"]]),
                    "comments_on_gst" => get_in(gst, ["ai_summary", "summary"]),
                    "filing_delay_days" =>
                      if row["is_late"] do
                        1
                      else
                        0
                      end,
                    "udfd" =>
                      dispatch.(dispatch, :udf, [
                        %{"Filing Status" => row["filing_status"], "Period" => row["period"]}
                      ])
                  },
                  "udfd" =>
                    dispatch.(dispatch, :udf, [
                      %{
                        "Turnover" => row["turnover"],
                        "Filing Status" => row["filing_status"],
                        "Is Late" => row["is_late"],
                        "Source" => row
                      }
                    ])
                }
              end)

            %{
              "company_gst_returns" => returns,
              "udfd" =>
                dispatch.(dispatch, :udf, [
                  %{
                    "PAN" => gst["pan"],
                    "Legal Name" => gst["legal_name"],
                    "Annual Totals" => gst["annual_totals"],
                    "Consolidated Summary" => gst["consolidated_summary"],
                    "AI Summary" => gst["ai_summary"]
                  }
                ])
            }

          {:statement_values, [statement]} ->
            statement
            |> Map.get("categories", [])
            |> Enum.flat_map(&(Map.get(&1, "groups") || []))
            |> Enum.flat_map(&(Map.get(&1, "line_items") || []))
            |> Map.new(&{&1["item_code"], &1["item_value"]})

          {:statement_rows, [statement, category_fragment, value_field]} ->
            statement
            |> Map.get("categories", [])
            |> Enum.filter(
              &String.contains?(String.upcase(to_string(&1["category"])), category_fragment)
            )
            |> Enum.flat_map(&(Map.get(&1, "groups") || []))
            |> Enum.flat_map(&(Map.get(&1, "line_items") || []))
            |> Enum.map(fn item ->
              %{
                "name" => item["item_name"],
                "udfd" =>
                  dispatch.(dispatch, :udf, [
                    %{
                      "Item Code" => item["item_code"],
                      "Formula" => item["formula"],
                      "Sequence" => item["sequence"]
                    }
                  ])
              }
              |> Map.put(value_field, dispatch.(dispatch, :money, [item["item_value"]]))
            end)

          {:create_application, [attrs]} ->
            with {:ok, attrs} <- dispatch.(dispatch, :put_initial_stage_attrs, [attrs]) do
              result =
                Dash.NetworkUtils.update_version(
                  fn product ->
                    changeset =
                      Dash.Applications.change_application(
                        struct(Dash.Applications.Application, product_id: product.id),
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

              # %Module{} literals (construction AND pattern match) require the
              # struct's module to already be compile-time loaded wherever this
              # AST is compiled. Under Code.eval_quoted (how the DAG executor
              # runs a decoded metaflow AST per run) that resolution can fail
              # outright with a CompileError, crashing the whole run before any
              # step executes — reproduced locally; struct/2 and is_struct/2
              # only touch the module at runtime and don't have this failure
              # mode. See UBL_udc.exs and the other Ardent metaflows for the
              # same %Dash.Applications.Application{} pattern if this recurs.
              case result do
                {:ok, {:ok, application}} when is_struct(application, Dash.Applications.Application) ->
                  {:ok, application}

                {:ok, application} when is_struct(application, Dash.Applications.Application) ->
                  {:ok, application}

                application when is_struct(application, Dash.Applications.Application) ->
                  {:ok, application}

                {:error, reason} ->
                  {:error, %{"error" => inspect(reason)}}

                other ->
                  {:error, %{"error" => inspect(other)}}
              end
            end

          {:put_initial_stage_attrs, [attrs]} ->
            # Keep an archived import in Application Creation. Approval below
            # completes this first stage to enter Data Validation. The separate
            # run_stage_actions step invokes its configured actions after commit.
            {:ok, attrs}

          {:validate_product_id, [product_id]} when product_id in [nil, ""] ->
            {:error, %{"error" => "application.product_id is required"}}

          {:validate_product_id, [_product_id]} ->
            :ok

          {:validate_primary_entity_type, [%{"sources" => sources}]} ->
            lead = get_in(sources, ["lead-data.json", "result"]) || %{}
            primary = Map.get(lead, "primary") || %{}
            business = Map.get(primary, "business") || %{}
            entity_type = business["entity_type"] || get_in(lead, ["application", "entity_type"])

            if dispatch.(dispatch, :entity_kind, [entity_type]) == :unsupported do
              {:error,
               %{
                 "error" => "unsupported primary entity type",
                 "entity_type" => entity_type,
                 "supported_entity_tables" => [
                   "companies",
                   "partnership_firms",
                   "sole_proprietorships"
                 ]
               }}
            else
              :ok
            end

          {:entity_kind, [value]} when is_binary(value) ->
            normalized = value |> String.upcase() |> String.replace(~r/[^A-Z0-9]+/, "_")

            cond do
              String.contains?(normalized, "SOLE") or String.contains?(normalized, "PROPRIETOR") ->
                :sole_proprietorship

              String.contains?(normalized, "PARTNERSHIP") or normalized == "LLP" or
                  String.contains?(normalized, "LIMITED_LIABILITY_PARTNERSHIP") ->
                :partnership_firm

              String.contains?(normalized, "PRIVATE_LIMITED") or
                String.contains?(normalized, "PUBLIC_LIMITED") or normalized in ["COMPANY", "OPC"] ->
                :company

              true ->
                :unsupported
            end

          {:entity_kind, [_value]} ->
            :unsupported

          # CRM field names differ between extracts; normalize only known
          # channels and leave an unknown value blank so the BRE raises its
          # existing channel-capture gap instead of assuming Retail.
          {:sourcing_channel, [application]} when is_map(application) ->
            value =
              application["sourcing_channel"] || application["source_channel"] ||
                application["channel"] || application["policy_channel"]

            case value |> to_string() |> String.trim() |> String.downcase() do
              "kerala" -> "Kerela"
              "kerela" -> "Kerela"
              "dst" -> "DST"
              "retail" -> "Retail(2-100L)"
              "retail(2-100l)" -> "Retail(2-100L)"
              _ -> nil
            end

          {:sourcing_channel, [_application]} ->
            nil

          {:route_entity, [entity, :company]} ->
            {"companies", entity}

          {:route_entity, [entity, :partnership_firm]} ->
            {"partnership_firms",
             dispatch.(dispatch, :rename_entity_tree, [entity, :partnership_firm])}

          {:route_entity, [entity, :sole_proprietorship]} ->
            entity =
              dispatch.(dispatch, :rename_entity_tree, [
                entity |> Map.delete("ownership_info"),
                :sole_proprietorship
              ])

            {"sole_proprietorships", entity}

          {:rename_entity_tree, [value, kind]} when is_list(value) ->
            Enum.map(value, &dispatch.(dispatch, :rename_entity_tree, [&1, kind]))

          {:rename_entity_tree, [value, kind]} when is_map(value) ->
            Map.new(value, fn {key, child} ->
              dispatch.(dispatch, :rename_entity_child, [key, child, kind])
            end)

          {:rename_entity_tree, [value, _kind]} ->
            value

          {:rename_entity_child, ["company_gst_analysis", child, :partnership_firm]} ->
            {"partnership_firm_gst_analysis",
             %{
               "turnover" => child["gross_sales"],
               "comments_on_gst_return" => child["comments_on_gst"],
               "udfd" => child["udfd"]
             }}

          {:rename_entity_child, ["company_gst_analysis", child, :sole_proprietorship]} ->
            {"sole_proprietorship_gst_analysis",
             %{
               "turnover" => child["gross_sales"],
               "comments_on_gst" => child["comments_on_gst"],
               "udfd" => child["udfd"]
             }}

          {:rename_entity_child, [key, child, kind]} ->
            {dispatch.(dispatch, :rename_entity_key, [key, kind]),
             dispatch.(dispatch, :rename_entity_tree, [child, kind])}

          {:rename_entity_key, ["ownership_info", :partnership_firm]} ->
            "partnership_firm_ownership_info"

          {:rename_entity_key, ["company_profit_and_loss_account", :partnership_firm]} ->
            "partnership_firm_profit_and_loss_accounts"

          {:rename_entity_key, ["company_" <> suffix, :partnership_firm]} ->
            "partnership_firm_" <> suffix

          {:rename_entity_key, ["company_" <> suffix, :sole_proprietorship]} ->
            "sole_proprietorship_" <> suffix

          {:rename_entity_key, [key, _kind]} ->
            key

          {:reject_existing_application, [attrs]} ->
            exists? =
              case Dash.Applications.list_applications(%{
                     filters: [%{field: :lender_unique_id, op: :==, value: attrs["lender_unique_id"]}],
                     page_size: 100
                   }) do
                {:ok, {applications, _metadata}} ->
                  Enum.any?(applications, fn application ->
                    application.product_id == attrs["product_id"] and application.archived == false
                  end)

                _error ->
                  false
              end

            if exists? do
              {:error,
               %{
                 "error" => "application already exists for this product and source application id",
                 "lender_unique_id" => attrs["lender_unique_id"]
               }}
            else
              :ok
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
                {:error, %{"error" => Exception.message(error), "application_id" => application.id}}
            end

          {:materialize_documents, [payload, %{"documents" => documents}]}
          when is_list(documents) ->
            documents
            |> Enum.reduce_while({:ok, []}, fn file, {:ok, acc} ->
              filename = file["filename"]

              with {:ok, metadata} <- dispatch.(dispatch, :parse_document_filename, [filename]),
                   {:ok, attachment} <-
                     Dash.MetaFlows.MaterializedFileUploader.upload(%{
                       "path" => file["path"],
                       "name" => Path.basename(filename)
                     }) do
                document =
                  metadata
                  |> Map.put(:type, dispatch.(dispatch, :document_type, [filename]))
                  |> Map.put(:attachment, attachment)

                {:cont, {:ok, [document | acc]}}

              else
                {:error, reason} when is_map(reason) ->
                  {:halt, {:error, reason}}

                {:error, reason} ->
                  {:halt,
                   {:error,
                    %{
                      "error" =>
                        "could not upload #{Path.basename(filename)}: #{inspect(reason)}"
                    }}}
              end
            end)
            |> case do
              {:ok, documents} ->
                dispatch.(dispatch, :attach_documents, [payload, Enum.reverse(documents)])

              {:error, reason} ->
                {:error, reason}
            end

          {:materialize_documents, [payload, _source_document]} ->
            {:ok, payload}

          {:attach_documents, [payload, documents]} ->
            documents
            |> Enum.reduce_while({:ok, payload}, fn document, {:ok, acc} ->
              case dispatch.(dispatch, :attach_document, [acc, document]) do
                {:ok, updated} -> {:cont, {:ok, updated}}
                {:error, reason} -> {:halt, {:error, reason}}
              end
            end)
            |> case do
              {:ok, updated} ->
                {:ok, dispatch.(dispatch, :strip_internal_attachment_keys, [updated])}

              {:error, reason} ->
                {:error, reason}
            end

          {:attach_document, [payload, document]} ->
            collections = ["companies", "partnership_firms", "sole_proprietorships"]

            Enum.reduce_while(
              collections,
              {:error,
               %{
                 "error" => "document ApplicantId does not match an application entity",
                 "filename" => document.filename,
                 "applicant_id" => document.applicant_id
               }},
              fn collection, not_found ->
                entities = Map.get(payload, collection, [])

                case Enum.find_index(
                       entities,
                       &(&1["__source_applicant_id"] == document.applicant_id)
                     ) do
                  nil ->
                    {:cont, not_found}

                  index ->
                    keys = dispatch.(dispatch, :entity_attachment_keys, [collection])

                    case dispatch.(dispatch, :attach_entity_document, [
                           Enum.at(entities, index),
                           document,
                           keys
                         ]) do
                      {:ok, entity} ->
                        {:halt,
                         {:ok,
                          Map.put(payload, collection, List.replace_at(entities, index, entity))}}

                      {:error, reason} ->
                        {:halt, {:error, reason}}
                    end
                end
              end
            )

          {:entity_attachment_keys, ["companies"]} ->
            %{
              kyc: "company_kyc_info",
              financial: "company_financial_info",
              banks: "company_bank_accounts",
              financials: "company_itr_and_financials",
              gst: "company_gst",
              gst_returns: "company_gst_returns"
            }

          {:entity_attachment_keys, ["partnership_firms"]} ->
            %{
              kyc: "partnership_firm_kyc_info",
              financial: "partnership_firm_financial_info",
              banks: "partnership_firm_bank_accounts",
              financials: "partnership_firm_itr_and_financials",
              gst: "partnership_firm_gst",
              gst_returns: "partnership_firm_gst_returns"
            }

          {:entity_attachment_keys, ["sole_proprietorships"]} ->
            %{
              kyc: "sole_proprietorship_kyc_info",
              financial: "sole_proprietorship_financial_info",
              banks: "sole_proprietorship_bank_accounts",
              financials: "sole_proprietorship_itr_and_financials",
              gst: "sole_proprietorship_gst",
              gst_returns: "sole_proprietorship_gst_returns"
            }

          {:attach_entity_document, [entity, %{category: :kyc} = document, keys]} ->
            rows = Map.get(entity, keys.kyc, [])

            rows =
              dispatch.(dispatch, :merge_document_attachments, [
                rows,
                [document],
                "attachments"
              ])

            {:ok, Map.put(entity, keys.kyc, rows)}

          {:attach_entity_document,
           [entity, %{category: :bank_statement} = document, keys]} ->
            financial = Map.get(entity, keys.financial) || %{}
            accounts = Map.get(financial, keys.banks, [])

            case Enum.find_index(
                   accounts,
                   &(&1["__source_bank_account_id"] == document.bank_account_id)
                 ) do
              nil ->
                {:error,
                 %{
                   "error" => "bank statement BankAccountId does not match an imported bank account",
                   "filename" => document.filename,
                   "applicant_id" => document.applicant_id,
                   "bank_account_id" => document.bank_account_id
                 }}

              index ->
                accounts =
                  List.update_at(accounts, index, fn account ->
                    dispatch.(dispatch, :put_document_attachment, [account, document.attachment])
                  end)

                {:ok, Map.put(entity, keys.financial, Map.put(financial, keys.banks, accounts))}
            end

          {:attach_entity_document, [entity, %{category: :gst_return} = document, keys]} ->
            financial = Map.get(entity, keys.financial) || %{}
            gst = Map.get(financial, keys.gst) || %{}
            returns = Map.get(gst, keys.gst_returns, [])

            exact_index =
              Enum.find_index(
                returns,
                &dispatch.(dispatch, :gst_return_matches_document, [&1, document])
              )

            unknown_period? =
              document.financial_year in [nil, "", "UNKNOWN"] or
                document.return_year in [nil, "", "UNKNOWN"] or
                document.month in [nil, "", "00"]

            fallback_index =
              if is_nil(exact_index) and unknown_period? do
                case Integer.parse(to_string(document.sequence || "")) do
                  {sequence, ""} when sequence > 0 ->
                    gstin_returns =
                      Enum.filter(returns, fn gst_return ->
                        dispatch.(dispatch, :normalize_text, [gst_return["gstin"]]) ==
                          dispatch.(dispatch, :normalize_text, [document.gstin]) and
                          gst_return["gstin"] not in [nil, ""]
                      end)

                    candidate_returns =
                      case Enum.filter(gstin_returns, &(&1["return_filing_date"] not in [nil, ""])) do
                        [] -> gstin_returns
                        filed_returns -> filed_returns
                      end

                    case candidate_returns do
                      [] ->
                        nil

                      _ ->
                        # Unknown-period exports can contain multiple PDFs per
                        # GST return. Distribute them deterministically across
                        # the matching returns instead of assuming one file
                        # per return.
                        selected_return =
                          Enum.at(candidate_returns, rem(sequence - 1, length(candidate_returns)))

                        Enum.find_index(returns, fn gst_return -> gst_return == selected_return end)
                    end

                  _ ->
                    nil
                end
              else
                nil
              end

            case exact_index || fallback_index do
              nil ->
                {:error,
                 %{
                   "error" => "GST document does not match an imported GST return",
                   "filename" => document.filename,
                   "applicant_id" => document.applicant_id,
                   "gstin" => document.gstin,
                   "financial_year" => document.financial_year,
                   "month" => document.month
                 }}

              index ->
                returns =
                  List.update_at(returns, index, fn gst_return ->
                    dispatch.(dispatch, :put_document_attachment, [
                      gst_return,
                      document.attachment
                    ])
                  end)

                gst = Map.put(gst, keys.gst_returns, returns)
                {:ok, Map.put(entity, keys.financial, Map.put(financial, keys.gst, gst))}
            end

          {:attach_entity_document, [entity, %{category: :itr} = document, keys]} ->
            financial = Map.get(entity, keys.financial) || %{}
            rows = Map.get(financial, keys.financials, [])

            case Enum.find_index(
                   rows,
                   fn row ->
                     financial_year =
                       dispatch.(dispatch, :normalize_year, [row["financial_year"]])

                     itr_details =
                       Map.get(row, "company_itr") ||
                         Map.get(row, "partnership_firm_itr") ||
                         Map.get(row, "sole_proprietorship_itr") ||
                         %{}

                     assessment_year =
                       dispatch.(dispatch, :normalize_year, [
                         row["assessment_year"] || itr_details["assessment_year"] ||
                           get_in(itr_details, ["udfd", "Source", "assessment_year"])
                       ])

                     document.financial_year in [financial_year, assessment_year]
                   end
                 ) do
              nil ->
                {:error,
                 %{
                   "error" =>
                     "ITR document year does not match an imported financial year or assessment year",
                   "filename" => document.filename,
                   "applicant_id" => document.applicant_id,
                   "financial_year" => document.financial_year
                 }}

              index ->
                rows =
                  List.update_at(rows, index, fn row ->
                    dispatch.(dispatch, :put_document_attachment, [row, document.attachment])
                  end)

                {:ok, Map.put(entity, keys.financial, Map.put(financial, keys.financials, rows))}
            end

          {:put_document_attachment, [row, attachment]} ->
            key = attachment["s3_path"]
            attachments = %{key => attachment}
            Map.update(row, "attachments", attachments, &Map.merge(&1 || %{}, attachments))

          {:gst_return_matches_document, [gst_return, document]} ->
            gstin_matches? =
              dispatch.(dispatch, :normalize_text, [gst_return["gstin"]]) ==
                dispatch.(dispatch, :normalize_text, [document.gstin])

            period = to_string(gst_return["return_period_from"] || "")
            expected_period = "#{document.return_year}-#{document.month}-"

            gstin_matches? and String.starts_with?(period, expected_period)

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

          {:document_folder_id, [filename]} ->
            parts = Path.split(filename)
            index = Enum.find_index(parts, &(&1 == "documents"))

            folder =
              if index do
                Enum.at(parts, index + 1, "")
              else
                ""
              end

            case Regex.run(~r/_(\d+)(?:\s*\([^)]*\))?$/, folder, capture: :all_but_first) do
              [value] -> value
              _ -> nil
            end

          {:parse_document_filename, [filename]} ->
            basename = Path.basename(filename)
            root = basename |> Path.rootname() |> String.upcase()

            cond do
              String.starts_with?(root, "BANK_STATEMENT_") ->
                case Regex.run(
                       ~r/^BANK_STATEMENT_(\d+)_(\d+)_(\d+)$/,
                       root,
                       capture: :all_but_first
                     ) do
                  [applicant_id, bank_account_id, sequence] ->
                    {:ok,
                     %{
                       filename: basename,
                       category: :bank_statement,
                       applicant_id: applicant_id,
                       bank_account_id: bank_account_id,
                       sequence: sequence
                     }}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid bank statement filename",
                       "validation_stage" => "source_consolidation",
                       "filename" => basename,
                       "expected" =>
                         "BANK_STATEMENT_ApplicantId_BankAccountId_SequenceNumber.FileExtension"
                     }}
                end

              String.starts_with?(root, "GST_") and
                  not String.starts_with?(root, "GST_CERTIFICATE_") and
                  not String.contains?(root, "_FY_UNKNOWN_") ->
                case Regex.run(
                       ~r/^GST_(\d+)_([A-Z0-9]+)_FY(\d{4}-\d{2})_(\d{2})_(\d+)$/,
                       root,
                       capture: :all_but_first
                     ) do
                  [applicant_id, gstin, financial_year, month, sequence] ->
                    normalized_year = dispatch.(dispatch, :normalize_year, [financial_year])
                    [start_year, end_year] = String.split(normalized_year, "-")
                    {month_number, ""} = Integer.parse(month)
                    return_year = if month_number >= 4, do: start_year, else: end_year

                    {:ok,
                     %{
                       filename: basename,
                       category: :gst_return,
                       applicant_id: applicant_id,
                       gstin: gstin,
                       financial_year: normalized_year,
                       month: month,
                       return_year: return_year,
                       sequence: sequence
                     }}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid GST document filename",
                       "validation_stage" => "source_consolidation",
                       "filename" => basename,
                       "expected" =>
                         "GST_ApplicantId_GSTIN_FinancialYear_Month_SequenceNumber.FileExtension"
                     }}
                end

              String.starts_with?(root, "GST_") and
                  not String.starts_with?(root, "GST_CERTIFICATE_") ->
                case Regex.run(
                       ~r/^GST_(\d+)_([A-Z0-9]+)_FY_UNKNOWN_(\d{2})_(\d+)$/,
                       root,
                       capture: :all_but_first
                     ) do
                  [applicant_id, gstin, month, sequence] ->
                    {:ok,
                     %{
                       filename: basename,
                       category: :gst_return,
                       applicant_id: applicant_id,
                       gstin: gstin,
                       financial_year: nil,
                       month: if(month == "00", do: nil, else: month),
                       return_year: nil,
                       sequence: sequence
                     }}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid GST document filename",
                       "validation_stage" => "source_consolidation",
                       "filename" => basename,
                       "expected" =>
                         "GST_ApplicantId_GSTIN_FinancialYear_Month_SequenceNumber.FileExtension"
                     }}
                end

              String.starts_with?(root, "ITR_") ->
                case Regex.run(
                       ~r/^ITR_(\d+)_FY(\d{4}-\d{2})_(\d+)$/,
                       root,
                       capture: :all_but_first
                     ) do
                  [applicant_id, financial_year, sequence] ->
                    {:ok,
                     %{
                       filename: basename,
                       category: :itr,
                       applicant_id: applicant_id,
                       financial_year:
                         dispatch.(dispatch, :normalize_year, [financial_year]),
                       sequence: sequence
                     }}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid ITR document filename",
                       "validation_stage" => "source_consolidation",
                       "filename" => basename,
                       "expected" =>
                         "ITR_ApplicantId_FinancialYear_SequenceNumber.FileExtension"
                     }}
                end

              true ->
                case Regex.run(~r/^(.+)_(\d+)_(\d+)$/, root, capture: :all_but_first) do
                  [_document_type, applicant_id, sequence] ->
                    {:ok,
                     %{
                       filename: basename,
                       category: :kyc,
                       applicant_id: applicant_id,
                       sequence: sequence
                     }}

                  _ ->
                    {:error,
                     %{
                       "error" => "invalid general document filename",
                       "validation_stage" => "source_consolidation",
                       "filename" => basename,
                       "expected" =>
                         "DocumentType_ApplicantId_SequenceNumber.FileExtension"
                     }}
                end
            end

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

          {:log_info, [event_name]} ->
            %{
              skip: true,
              event_name: event_name,
              log_values: %{user_name: "MetaFlow", user_role_name: "Automation"}
            }

          {:first_gstin, [gst]} ->
            get_in(gst, ["gstins", Access.at(0), "gstin"])

          {:owner_identity, [owner]} ->
            dispatch.(dispatch, :normalize_text, [
              dispatch.(dispatch, :first_present, [
                [
                  owner["primary_id_value"],
                  owner["mobile"],
                  owner["email"],
                  [owner["name"], dispatch.(dispatch, :join_name, [owner]), owner["dob"]]
                  |> Enum.reject(&(&1 in [nil, ""]))
                  |> Enum.join("|")
                ]
              ])
            ])

          {:first_present, [values]} when is_list(values) ->
            Enum.find(values, fn
              nil -> false
              value when is_binary(value) -> String.trim(value) not in ["", "NA", "N/A"]
              _value -> true
            end)

          {:normalize_text, [nil]} ->
            nil

          {:normalize_text, [value]} ->
            value |> to_string() |> String.trim() |> String.upcase() |> String.replace(~r/\s+/, " ")

          {:join_name, [person]} ->
            [person["first_name"], person["middle_name"], person["last_name"]]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" ")

          {:normalize_year, [nil]} ->
            nil

          {:normalize_year, ["FY " <> year]} ->
            dispatch.(dispatch, :normalize_year, [year])

          {:normalize_year, [year]} ->
            String.replace(to_string(year), ~r/^(\d{4})-(\d{2})$/, "\\1-20\\2")

          {:indian_date, [value]} when value in [nil, ""] ->
            nil

          {:indian_date,
           [<<day::binary-size(2), "-", month::binary-size(2), "-", year::binary-size(4)>>]} ->
            "#{year}-#{month}-#{day}"

          {:indian_date, [value]} ->
            value

          {:itr_date, [value]} when value in [nil, ""] ->
            nil

          {:itr_date, [value]} when is_binary(value) ->
            with [day, month_name, year] <- String.split(value, "-"),
                 4 <- String.length(year),
                 month when not is_nil(month) <- dispatch.(dispatch, :month_number, [month_name]),
                 {day, ""} <- Integer.parse(day),
                 {year, ""} <- Integer.parse(year),
                 {:ok, date} <- Date.new(year, month, day) do
              Date.to_iso8601(date)
            else
              _ -> nil
            end

          {:itr_date, [_value]} ->
            nil

          {:month_number, [month_name]} ->
            ~w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)
            |> Enum.find_index(&(&1 == month_name))
            |> case do
              nil -> nil
              index -> index + 1
            end

          {:slash_date, [value]} when value in [nil, ""] ->
            nil

          {:slash_date,
           [<<day::binary-size(2), "/", month::binary-size(2), "/", year::binary-size(4)>>]} ->
            "#{year}-#{month}-#{day}"

          {:slash_date, [value]} ->
            value

          {:bank_month_name, [value]} when is_binary(value) ->
            with [month_name, _year] <- String.split(value, "-"),
                 month when not is_nil(month) <- dispatch.(dispatch, :month_number, [month_name]) do
              Enum.at(
                ~w(January February March April May June July August September October November December),
                month - 1
              )
            else
              _ -> nil
            end

          {:bank_month_name, [_value]} ->
            nil

          {:bank_month_date, [value, edge]} when is_binary(value) ->
            with [month_name, year_text] <- String.split(value, "-"),
                 month when not is_nil(month) <- dispatch.(dispatch, :month_number, [month_name]),
                 {parsed_year, ""} <- Integer.parse(year_text) do
              year = if String.length(year_text) == 2, do: 2000 + parsed_year, else: parsed_year
              first_day = Date.new!(year, month, 1)

              case edge do
                :start -> Date.to_iso8601(first_day)
                :end -> Date.to_iso8601(Date.end_of_month(first_day))
              end
            else
              _ -> nil
            end

          {:bank_month_date, [_value, _edge]} ->
            nil

          {:month_start, [year, month]} ->
            dispatch.(dispatch, :month_date, [year, month, :start])

          {:month_end, [year, month]} ->
            dispatch.(dispatch, :month_date, [year, month, :end])

          {:month_date, [year, month_name, edge]} ->
            months =
              ~w(January February March April May June July August September October November December)

            case Enum.find_index(months, &(&1 == month_name)) do
              nil ->
                nil

              index ->
                month = index + 1

                day =
                  if edge == :start do
                    1
                  else
                    Date.days_in_month(Date.new!(year, month, 1))
                  end

                Date.to_iso8601(Date.new!(year, month, day))
            end

          {:numeric, [nil]} ->
            0

          {:numeric, [value]} when is_number(value) ->
            value

          {:numeric, [value]} when is_binary(value) ->
            case Float.parse(value) do
              {number, _} -> number
              :error -> 0
            end

          {:money, [value]} when value in [nil, "", "NA", "N/A"] ->
            nil

          {:money, [value]} when is_number(value) ->
            round(value * 100)

          {:money, [value]} when is_binary(value) ->
            case value |> String.trim() |> String.replace(",", "") |> Float.parse() do
              {amount, ""} -> round(amount * 100)
              _ -> nil
            end

          {:money, [_value]} ->
            nil

          {:source_number, [value]} when is_number(value) ->
            value

          {:source_number, [value]} when is_binary(value) ->
            case value |> String.trim() |> String.replace(",", "") |> Float.parse() do
              {amount, ""} -> amount
              _ -> nil
            end

          {:source_number, [_value]} ->
            nil

          {:optional_numeric, [value]} when value in [nil, "", "NA"] ->
            nil

          {:optional_numeric, [value]} ->
            dispatch.(dispatch, :numeric, [value])

          {:integer, [value]} when is_integer(value) ->
            value

          {:integer, [value]} when is_float(value) ->
            trunc(value)

          {:integer, [value]} when is_binary(value) ->
            case Integer.parse(value) do
              {number, _} -> number
              :error -> nil
            end

          {:integer, [_value]} ->
            nil

          {:stringify, [nil]} ->
            nil

          {:stringify, [value]} ->
            to_string(value)

          {:title_case, [value]} when is_binary(value) ->
            value |> String.downcase() |> String.capitalize()

          {:title_case, [value]} ->
            value

          {:compact, [map]} ->
            Map.reject(map, fn {_key, value} -> value in [nil, "", %{}, []] end)

          {:udf, [map]} ->
            dispatch.(dispatch, :humanize_udf_value, [
              dispatch.(dispatch, :compact, [dispatch.(dispatch, :strip_unmapped_ids, [map])])
            ])

          {:strip_unmapped_ids, [value]} when is_list(value) ->
            Enum.map(value, fn argument_1 ->
              dispatch.(dispatch, :strip_unmapped_ids, [argument_1])
            end)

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
            Enum.map(value, fn argument_1 ->
              dispatch.(dispatch, :humanize_udf_value, [argument_1])
            end)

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
              |> Enum.map_join(" ", fn argument_1 ->
                dispatch.(dispatch, :humanize_udf_word, [argument_1])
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
        end
      end

      dispatch.(dispatch, :import, [materialized_inputs, product_id, run_id])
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
           get_in(state, ["steps", "run_stage_actions", "result"]) ||
             get_in(state, ["steps", "approval_gate", "result"]) ||
             get_in(state, ["steps", "import_ardent_crm", "result"])}
        else
          {:pending, %{"status" => run["status"]}}
        end
      end
    end
  ]
]

# Proven pattern, mirrored from combined_json_bulk_application_creation.exs
# (archive -> review -> approve). The form's own render/completion logic is
# separate from the DAG step's own waiting/done logic: the step returns
# {:waiting, ["form", encoded], state} until the form itself returns
# {:completed, %{"decision" => ...}}, which then arrives back at the step as
# message["form_result"].
approval_form_ast =
  quote do
    fn _inputs, step_results, current_user, saved_item, ctx ->
      workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
      run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)
      allowed? = Dash.MetaFlows.user_can_meta_flow?(current_user, run.meta_flow_id, :create)
      import_result = Map.get(step_results, "import_ardent_crm") || %{}
      case_pack_summary = Map.get(import_result, "case_pack_summary") || %{}

      if allowed? and is_map(saved_item) and saved_item["decision"] in ["Approve", "Reject"] do
        {:completed,
         %{
           "decision" => saved_item["decision"],
           "reviewed_by" => current_user.id,
           "reviewed_at" => DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        checklist_rows =
          case_pack_summary
          |> Map.get("items", [])
          |> Enum.map(fn item ->
            [
              item["section"],
              item["requirement"],
              item["coverage"],
              item["evidence"],
              item["status"],
              item["next_step"]
            ]
          end)

        actions =
          if allowed? do
            Enum.map([{"Approve & Activate", "Approve"}, {"Reject", "Reject"}], fn {label, decision} ->
              [
                "live_component",
                %{
                  module: DashWeb.Components.ActionButtonComponent,
                  id: "case-pack-approval-#{ctx.run_id}-#{decision}",
                  label: label,
                  data: %{"decision" => decision},
                  fun: fn data, _application, _user -> {:saved, data} end
                }
              ]
            end)
          else
            [["text", "A user with permission to create MetaFlow runs must review this case."]]
          end

        {:waiting,
         [
           "layout",
           "Review case pack checklist",
           [
             "multi",
             [
               ["text", "Case Pack Decision: #{Map.get(case_pack_summary, "decision", "NOT ASSESSED")}"],
               [
                 "table",
                 [
                   "Case Pack Validation",
                   [["Section", "Requirement", "Coverage evaluated", "Evidence found", "Status", "Required action"] | checklist_rows]
                 ]
               ],
               ["text", "Approve activates this application. Reject leaves it archived."]
             ] ++ actions
           ]
         ], %{"status" => "waiting"}}
      end
    end
  end

approval_form_encoded = approval_form_ast |> :erlang.term_to_binary() |> Base.encode64()

dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, _workflow_state, _application ->
      product_id = unquote(ardent_product_id)

      importer = unquote(importer_function_ast)

      render = fn result ->
        application_id = Map.get(result, "application_id")
        case_pack_summary = Map.get(result, "case_pack_summary") || %{}

        case_pack_rows =
          if map_size(case_pack_summary) == 0 do
            []
          else
            missing_rows =
              case_pack_summary
              |> Map.get("items", [])
              |> Enum.filter(&(&1["status"] not in ["PASS", "AVAILABLE"]))
              |> Enum.map(fn item ->
                [
                  "#{item["section"]} — #{item["requirement"]}",
                  "#{item["status"]}: #{item["next_step"]}"
                ]
              end)

            [
              ["Case Pack Decision", Map.get(case_pack_summary, "decision", "NOT ASSESSED")],
              ["Evidence available", to_string(Map.get(case_pack_summary, "passed_count", 0))],
              ["Mandatory missing", to_string(Map.get(case_pack_summary, "mandatory_missing_count", 0))],
              ["Needs review", to_string(Map.get(case_pack_summary, "review_count", 0))],
              ["Sources received", "#{Map.get(case_pack_summary, "source_received_count", 0)}/#{Map.get(case_pack_summary, "source_expected_count", 0)}"]
            ] ++ missing_rows
          end

        [
          "list",
          [
            "Ardent CRM Import",
            [
              ["Status", Map.get(result, "status") || "failed"],
              ["Stage actions", Map.get(result, "stage_actions_status") || "not run"],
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
              ["Source files", length(Map.get(result, "source_files", []))],
              ["Review task", inspect(Map.get(result, "review_task") || "not created")],
              ["Error", Map.get(result, "error") || ""]
              | case_pack_rows
            ]
          ]
        ]
      end

      [
        [
          [
            "import_ardent_crm",
            "Import Ardent CRM Application",
            [[]],
            fn wi, _step_results, _message, ctx ->
              case importer.(wi, product_id, ctx.run_id) do
                {:ok, result} ->
                  {:ok, Map.put(result, "render_component", render.(result))}

                {:error, reason} ->
                  {:failed, Map.put(reason, "render_component", render.(reason))}
              end
            end
          ],
          [
            "approval_gate",
            "Review and activate application",
            [["import_ardent_crm"]],
            fn _wi, step_results, message, ctx ->
              try do
                import_result = Map.fetch!(step_results, "import_ardent_crm")
                application_id = Map.get(import_result, "application_id")
                lender_unique_id = Map.get(import_result, "lender_unique_id")
                decision = if is_map(message), do: Map.get(message, "form_result"), else: nil

                cond do
                  is_nil(application_id) ->
                    {:failed, %{"status" => "failed", "error" => "import produced no application to review"}}

                  is_map(decision) and decision["decision"] in ["Approve", "Reject"] ->
                    reviewer = Dash.Accounts.get_user!(Map.fetch!(decision, "reviewed_by"))
                    workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
                    run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)

                    if Dash.MetaFlows.user_can_meta_flow?(reviewer, run.meta_flow_id, :create) do
                      if decision["decision"] == "Reject" do
                        {:ok, Map.merge(import_result, Map.put(decision, "status", "rejected"))}
                      else
                        result =
                          Dash.Repo.transaction(fn ->
                            application = Dash.Applications.get_application!(application_id)

                            # Same readiness gate as combined_json_bulk_application_creation.exs
                            # (product still matches, GPT extraction finished), plus a
                            # live-duplicate check — a case that only became a duplicate
                            # after archived creation must still block activation.
                            duplicate_exists? =
                              case Dash.Applications.list_applications(%{
                                     filters: [
                                       %{field: :lender_unique_id, op: :==, value: lender_unique_id}
                                     ],
                                     page_size: 100
                                   }) do
                                {:ok, {applications, _metadata}} ->
                                  Enum.any?(applications, fn other ->
                                    other.id != application.id and
                                      other.product_id == application.product_id and
                                      other.archived == false
                                  end)

                                _error ->
                                  false
                              end

                            cond do
                              application.product_id != product_id or application.gpt_extract != true or
                                  application.extraction_status != "COMPLETED" ->
                                Dash.Repo.rollback("application is no longer ready for activation")

                              duplicate_exists? ->
                                Dash.Repo.rollback(
                                  "a live application already exists for lender unique id #{lender_unique_id}"
                                )

                              true ->
                                product_details = Dash.Products.get_product_details!(product_id)

                                case Dash.Applications.Stages.first(product_details.application_requirements) do
                                  {:ok, first_stage_name} ->
                                    completed_stage = String.trim(first_stage_name)
                                    stages_meta = Map.get(application, :stages_meta) || %{}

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

                                    case Dash.NetworkUtils.update_version(
                                           fn product ->
                                             application
                                             |> Dash.Applications.change_application(%{
                                               "archived" => false,
                                               "completed_stage" => completed_stage,
                                               "stages_meta" => Map.put(stages_meta, completed_stage, stage_meta),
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

                                  {:error, :missing_stages} ->
                                    Dash.Repo.rollback("product has no configured application stages")
                                end
                            end
                          end)

                        case result do
                          {:ok, updated_id} ->
                            {:ok,
                             Map.merge(import_result, Map.merge(decision, %{
                               "status" => "activated",
                               "application_id" => updated_id
                             }))}

                          {:error, reason} ->
                            {:failed,
                             Map.merge(import_result, Map.merge(decision, %{
                               "status" => "failed",
                               "error" => inspect(reason)
                             }))}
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
                  {:failed, %{"status" => "failed", "error" => Exception.message(error)}}
              end
            end
          ],
          [
            "run_stage_actions",
            "Generate summaries and checks",
            [["approval_gate"]],
            fn _wi, step_results, _message, _ctx ->
              approval_result = Map.fetch!(step_results, "approval_gate")

              {outcome, result} =
                case approval_result["status"] do
                  "rejected" ->
                    {:ok, Map.put(approval_result, "stage_actions_status", "skipped")}

                  "activated" ->
                    # Activation has committed. Report runner failures separately
                    # while retaining the application ID and approval result.
                    try do
                      application_id = Map.fetch!(approval_result, "application_id")
                      stage = Dash.Applications.get_current_stage(application_id)
                      Dash.Automation.Runner.run(application_id, stage)

                      {:ok,
                       Map.merge(approval_result, %{
                         "stage_actions_status" => "completed",
                         "stage" => stage
                       })}
                    rescue
                      error ->
                        {:failed,
                         Map.merge(approval_result, %{
                           "stage_actions_status" => "failed",
                           "error" => Exception.message(error)
                         })}
                    catch
                      kind, reason ->
                        {:failed,
                         Map.merge(approval_result, %{
                           "stage_actions_status" => "failed",
                           "error" => inspect({kind, reason})
                         })}
                    end

                  _ ->
                    {:failed,
                     Map.merge(approval_result, %{
                       "stage_actions_status" => "not run",
                       "error" => "application was not activated"
                     })}
                end

              {outcome, Map.put(result, "render_component", render.(result))}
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
