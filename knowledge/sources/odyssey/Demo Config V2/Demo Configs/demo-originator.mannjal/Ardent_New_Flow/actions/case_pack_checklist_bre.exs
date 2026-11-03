# Ardent UBL — Case Pack Checklist BRE
# The CRM-import MetaFlow writes this assessment to application.udfd once.
# This BRE only renders that persisted assessment in Insights.

application = Map.get(info, :application) || Map.get(info, "application") || %{}
application_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
case_pack_summary = Map.get(application_udfd, "Case Pack Checklist", %{})

section_form = fn section_label ->
  encoded =
    quote do
      fn application, _user ->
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
        |> Enum.flat_map(fn {label, prefix, collection, namespace} ->
          application
          |> get2.(String.to_atom(collection), collection)
          |> as_list.()
          |> Enum.map(&{label, prefix, namespace, &1})
        end)

        section = unquote(section_label)
        application_id = get2.(application, :id, "id")

        form_table = fn entity, prefix, namespace, title, assoc, records, module_name, edit_key, extra_assigns ->
          entity_id = get2.(entity, :id, "id")
          entity_name = get2.(entity, :name, "name") || title
          module = Module.concat(["DashWeb", namespace, module_name, "FormComponent"])
          module_assigns = Map.merge(%{
            :application_id => application_id,
            String.to_atom(prefix <> "_id") => entity_id,
            String.to_atom(prefix <> "_name") => entity_name
          }, extra_assigns)

          ["table_form", %{
            title: title <> " — " <> entity_name,
            records: records,
            row_id: :id,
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
              action_form: [target_module: module, inner_id: "case-pack-" <> assoc, layout_key: assoc, module_assigns: module_assigns],
              on_new: fn _ctx -> %{action: :new, module_assigns: module_assigns} end,
              on_edit: fn record, _ctx -> %{action: :edit, module_assigns: Map.put(module_assigns, edit_key, record)} end
            }
          }]
        end

        render_entity = fn {_, prefix, namespace, entity} ->
          case section do
            "KYC" ->
              assoc = prefix <> "_kyc_info"
              records = entity |> get2.(String.to_atom(assoc), assoc) |> as_list.()
              form_table.(entity, prefix, namespace, "KYC documents", assoc, records, "KycInfoLive", :kyc_info, %{})

            "Business" ->
              assoc = prefix <> "_business_info"
              records = entity |> get2.(String.to_atom(assoc), assoc) |> as_list.()
              form_table.(entity, prefix, namespace, "Business information", assoc, records, "BusinessInfoLive", :business_info, %{})

            "Bank" ->
              financial = entity |> get2.(String.to_atom(prefix <> "_financial_info"), prefix <> "_financial_info") |> as_map.()
              assoc = prefix <> "_bank_accounts"
              records = financial |> get2.(String.to_atom(assoc), assoc) |> as_list.()
              module_name = %{"Company" => "CompanyBankAccountLive", "PartnershipFirm" => "PartnershipFirmBankAccountLive", "SoleProprietorship" => "SoleProprietorshipBankAccountLive"}[namespace]
              form_table.(entity, prefix, namespace, "Bank accounts", assoc, records, module_name, String.to_atom(prefix <> "_bank_account"), %{String.to_atom(prefix <> "_financial_info_id") => get2.(financial, :id, "id")})

            "Income" ->
              financial = entity |> get2.(String.to_atom(prefix <> "_financial_info"), prefix <> "_financial_info") |> as_map.()
              itr_assoc = prefix <> "_itr_and_financials"
              itr_records = financial |> get2.(String.to_atom(itr_assoc), itr_assoc) |> as_list.()
              itr_module = %{"Company" => "CompanyITRAndFinancialsLive", "PartnershipFirm" => "PartnershipFirmITRAndFinancialLive", "SoleProprietorship" => "SoleProprietorshipITRAndFinancialsLive"}[namespace]
              itr = form_table.(entity, prefix, namespace, "ITR and financial statements", itr_assoc, itr_records, itr_module, String.to_atom(itr_assoc), %{String.to_atom(prefix <> "_financial_info_id") => get2.(financial, :id, "id")})
              gst = financial |> get2.(String.to_atom(prefix <> "_gst"), prefix <> "_gst") |> as_map.()
              gst_assoc = prefix <> "_gst_returns"
              gst_records = gst |> get2.(String.to_atom(gst_assoc), gst_assoc) |> as_list.()
              gst_module = %{"Company" => "CompanyGSTReturnLive", "PartnershipFirm" => "PartnershipFirmGSTReturnLive", "SoleProprietorship" => "SoleProprietorshipGSTReturnLive"}[namespace]
              gst_form = form_table.(entity, prefix, namespace, "GST returns", gst_assoc, gst_records, gst_module, String.to_atom(prefix <> "_gst_return"), %{String.to_atom(prefix <> "_financial_info_id") => get2.(financial, :id, "id"), String.to_atom(prefix <> "_gst_id") => get2.(gst, :id, "id")})
              ["multi", [itr, gst_form]]
          end
        end

        if section == "App" do
          [
            ["application", ["text", "Application"], ["action_form", %{
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "case-pack-application-" <> to_string(application_id || :new),
              action: :edit,
              layout_key: "application",
              module_assigns: %{application_id: application_id, application: application, product: get2.(application, :product, "product")}
            }]]
          ]
        else
          forms = Enum.map(entity_sets, fn {label, prefix, namespace, entity} ->
            [prefix, ["text", get2.(entity, :name, "name") || label], render_entity.({label, prefix, namespace, entity})]
          end)

          if forms == [], do: [["empty-section", ["text", section], ["text", "No borrower records available."]]], else: forms
        end
      end
    end
    |> Macro.to_string()
    |> Base.encode64()

  ["form", section_label, encoded]
end

section_location = fn section ->
  section_text = String.downcase(to_string(section || ""))
  label = cond do
    String.contains?(section_text, "kyc") -> "KYC"
    String.contains?(section_text, "business") or String.contains?(section_text, "premises") -> "Business"
    String.contains?(section_text, "bank") -> "Bank"
    String.contains?(section_text, "income") -> "Income"
    String.contains?(section_text, "application") -> "App"
    true -> nil
  end

  if label, do: section_form.(label), else: ["text", "—"]
end

badge = fn status, severity ->
  case status do
    status when status in ["PASS", "AVAILABLE", "READY_FOR_VALIDATION"] -> ["badge-success", status]
    "PARTIAL" -> ["badge-warning", "PARTIAL"]
    "REVIEW" -> ["badge-warning", "REVIEW"]
    "NO_GO" -> ["badge-error", "NO GO"]
    "CANNOT_PROCEED" -> ["badge-error", "CANNOT PROCEED"]
    "MISSING" when severity == "MANDATORY" -> ["badge-error", "MISSING"]
    "MISSING" -> ["badge-warning", "MISSING"]
    _ -> ["badge-info", "NOT ASSESSED"]
  end
end

case_pack_rows =
  case Map.get(case_pack_summary, "items", []) do
    items when is_list(items) ->
      Enum.map(items, fn item ->
        requirement = Map.get(item, "requirement", "-")
        status = Map.get(item, "status", "-")
        severity = Map.get(item, "severity", "-")
        section = Map.get(item, "section", "-")

        [
          "#{section} — #{requirement}",
          section_location.(section),
          Map.get(item, "coverage", "-"),
          badge.(status, severity),
          Map.get(item, "evidence", "No matching upload"),
          Map.get(item, "next_step", Map.get(item, "expected", "-"))
        ]
      end)

    _ -> []
  end

manifest_present? = case_pack_rows != []

info =
  check(
    info,
    "Case Pack Checklist Imported",
    if(manifest_present?, do: :passed, else: :failed),
    required: true
  )

case_pack_rows =
  if manifest_present? do
    case_pack_rows
  else
    [
      [
        "Case-pack manifest",
        ["text", "—"],
        "Not available",
        ["badge-error", "MISSING"],
        "No persisted Case Pack Checklist was found on this application",
        "Re-run the CRM import before continuing Data Validation"
      ]
    ]
  end

info =
  summary(
    info,
    "CASE PACK READINESS — #{Map.get(case_pack_summary, "decision", "NOT ASSESSED")}",
    :table,
    [["Requirement", "Section location", "Coverage", "Status", "Evidence found", "Required action"] | case_pack_rows]
  )

info
