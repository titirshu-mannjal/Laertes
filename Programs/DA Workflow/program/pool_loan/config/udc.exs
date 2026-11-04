# DA Pool Loan (Direct Assignment) UDC. Status: DRAFT, not run on Dash.
# Provenance (honest): generated from precedent blocks, not an in-place edit of the B SBL file. Form blocks are copied from
# gold_loans/udc.exs l.724-815 (scoped forms), Muthoot HF/udc.exs l.12902-13075 (payment form) and corporate_banking/company_udc.exs
# l.4029-4057 (ZIP export), edited as DA-Build-Plan.md s5.6 says. The udf/uds/udl/stages binding shape and the status-options UDL
# follow B SBL/udc.exs (l.15333, l.16149-16159). Fields, stages and tasks come from the plan s5.1-s5.5.
# Originator validation is out of scope (decision 6 Oct 2026): no Originator Review stage, no companies form, no rating deviation, no O1-O8.
# Forms marked PROVE in the plan are proved by the Dash UDC test.

uds = %{}

dd_ast = quote do
  fn application, _user ->
    # Scoped form over application.udfd: Dash saves only this form's fields, which replaced every other field on the record
    # (9 Oct 2026: saving the shortlist criteria wiped the deal's terms and loan list; saving a DD form wiped the loan's
    # screening). This udv (pattern: Ardent ardent_ubl/fos.exs build_pd_application_form) merges the form's fields into the
    # record's existing udfd before the save.
    merge_udv = fn changeset ->
      # Merge at write time. Dash applies this udv before it casts the form's fields, so a merge done here directly is
      # overwritten by the cast and the save keeps only the form's fields (9 Oct 2026: DA-ORGY-012 deal and LN00104/LN00121).
      # prepare_changes runs inside the repo update, after the cast, against the saved record.
      Ecto.Changeset.prepare_changes(changeset, fn cs ->
        saved =
          case Map.get(cs.data, :id) && cs.repo.get(Dash.Applications.Application, cs.data.id) do
            %{udfd: u} when is_map(u) -> u
            _ -> %{}
          end
        Ecto.Changeset.put_change(cs, :udfd, Map.merge(saved, Ecto.Changeset.get_field(cs, :udfd) || %{}))
      end)
    end
    # Due-diligence review (layout follows Ardent_New_Flow/UBL_udc.exs credit_review_context_ast / maker_review_ast:
    # read-only ["table", ...] blocks above an editable table_form). Built live when the task opens, from the loan's own fields:
    # the tape values, the deal terms and limits MF1 copied from the DA Deal, and MF1's rule results (failed_rules / fail_reasons),
    # so this checklist always agrees with the screening. Details stay in Insights.
    application_id = Map.get(application, :id) || Map.get(application, "id")
    application_product = Map.get(application, :product) || Map.get(application, "product")
    udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
    v = fn k -> case Map.get(udfd, k) do nil -> ""; x -> x |> to_string() |> String.trim() end end
    show = fn k -> case v.(k) do "" -> "-"; x -> x end end
    num = fn k ->
      case Float.parse(String.replace(v.(k), ",", "")) do
        {n, _} -> n
        :error -> nil
      end
    end
    rupees = fn k ->
      case num.(k) do
        nil -> "-"
        n -> "Rs " <> (n |> round() |> Integer.to_string() |> String.reverse() |> String.replace(~r/(\d{3})(?=\d)/, "\\1,") |> String.reverse())
      end
    end
    date = fn k -> case Date.from_iso8601(String.slice(v.(k), 0, 10)) do {:ok, d} -> d; _ -> nil end end
    months_between = fn d1, d2 -> (d2.year - d1.year) * 12 + (d2.month - d1.month) - if(d2.day < d1.day, do: 1, else: 0) end
    secured = String.downcase(v.("secured")) in ["true", "yes", "y", "1"]
    cut = date.("cut_off_date")
    mhp = case {date.("cersai_registration_date"), cut} do {%Date{} = c, %Date{} = t} -> months_between.(c, t); _ -> nil end

    failed = v.("failed_rules") |> String.split(";", trim: true) |> Enum.map(&String.trim/1)
    reasons = v.("fail_reasons") |> String.split(";", trim: true) |> Enum.map(&String.trim/1)
    reason_for = fn id ->
      Enum.find_value(reasons, "", fn r ->
        cond do
          String.starts_with?(r, id <> " (") -> r |> String.split(") ", parts: 2) |> List.last()
          String.starts_with?(r, id <> ":") -> String.trim_leading(r, id <> ":") |> String.trim()
          true -> nil
        end
      end)
    end
    missing? = fn id -> Enum.any?(reasons, &(&1 == id <> ": data missing")) end
    na_unsecured? = Enum.any?(reasons, &String.starts_with?(&1, "S1/S2: N/A"))

    # {rule, deal term, deal limit, this loan's value, kind}
    terms = [
      {"L1", "Not overdue at cut-off", "Overdue up to " <> rupees.("lim_max_overdue_rs"), rupees.("overdue_at_cutoff") <> ", current DPD " <> show.("current_dpd"), "Blocking"},
      {"L2", "Max days past due since inception", "Up to " <> show.("lim_max_dpd_history") <> " days", show.("max_dpd_since_inception") <> " days", "Waivable"},
      {"L3", "Holding period from CERSAI registration (secured, tenure over 24 months)", "At least " <> show.("lim_min_mhp_months") <> " months", (if mhp, do: "#{mhp} months", else: "-"), "Blocking"},
      {"L3A", "Seasoning (months on book)", "At least " <> show.("lim_min_mob_months") <> " months", show.("mob_months") <> " months", "Waivable"},
      {"L4", "Original tenure", "Up to " <> show.("lim_max_tenure_months") <> " months", show.("tenure_months") <> " months", "Waivable"},
      {"L6", "Monthly repayment", "Monthly", show.("repayment_frequency"), "Waivable"},
      {"L7", "Not restructured", "Not restructured", (if v.("restructured") in ["Y", "y", "Yes"], do: "Restructured", else: "Not restructured"), "Blocking"},
      {"L8", "Standard asset", "Standard", show.("asset_classification"), "Blocking"},
      {"L9", "KYC verified", "Verified", show.("kyc_status"), "Blocking"},
      {"L11", "Fully disbursed", "Fully disbursed", (if v.("fully_disbursed") in ["N", "n", "No"], do: "Not fully disbursed", else: "Fully disbursed"), "Waivable"},
      {"L13", "Live loan (principal outstanding above zero)", "Above Rs 0", rupees.("pos_at_cutoff"), "Blocking"},
      {"S1", "Security registered on CERSAI", "Registered (secured loans)", (if v.("cersai_registration_date") == "", do: "Not registered", else: "Registered " <> v.("cersai_registration_date")), "Blocking"},
      {"S2", "LTV at sanction", "Up to " <> show.("lim_max_ltv_pct") <> "%", show.("ltv_at_sanction_pct") <> "%", "Waivable"},
      {"BN", "Bounces in the last 12 months", "Up to " <> show.("lim_max_bounces_12m"), show.("bounces_last_12m"), "Waivable"}
    ]

    terms = if "RT" in failed, do: [{"RT", "In the latest tape", "Present in the tape", "Removed by the originator", "Blocking"} | terms], else: terms
    term_rows =
      Enum.map(terms, fn {id, term, limit, value, kind} ->
        # Coloured badges, the same cells the Insights tables render: green met, red blocking miss, amber waivable miss or missing data.
        {result, reason} =
          cond do
            id in ["S1", "S2"] and (na_unsecured? or not secured) -> {["badge-info", "– Not applicable"], "Unsecured loan"}
            id in failed and kind == "Blocking" -> {["badge-error", "✗ Not met (blocking)"], reason_for.(id)}
            id in failed -> {["badge-warning", "✗ Not met (waivable)"], reason_for.(id)}
            missing?.(id) -> {["badge-warning", "? Data missing"], "The tape has no usable value for this term"}
            true -> {["badge-success", "✓ Met"], "-"}
          end
        [term, limit, value, result, if(reason == "", do: "-", else: reason)]
      end)

    attachments = Map.get(application, :attachments) || Map.get(application, "attachments") || %{}
    names = if is_map(attachments), do: attachments |> Map.values() |> Enum.map(fn d -> if is_map(d), do: to_string(Map.get(d, "client_name") || ""), else: "" end), else: []
    categories = [{"APPLICATION", "Application and loan agreement"}, {"BORROWER_KYC", "Borrower KYC"}, {"BUSINESS_KYC", "Business KYC"}, {"CREDIT", "Credit bureau and dedupe"},
      {"FINANCIALS", "Financials and bank statements"}, {"DISBURSAL", "Disbursal proof and NACH"}, {"REPAYMENT", "Repayment history"}] ++
      (if secured, do: [{"PROPERTY", "Property, legal and valuation"}], else: [])
    doc_rows =
      Enum.map(categories, fn {cat, label} ->
        n = Enum.count(names, &String.starts_with?(&1, cat <> "__"))
        [label, (if n > 0, do: ["badge-success", "✓ #{n} file(s)"], else: ["badge-error", "✗ Missing"])]
      end)

    label_of = fn [_badge, text] -> text end
    met = Enum.count(term_rows, fn [_, _, _, r, _] -> String.starts_with?(label_of.(r), "✓") end)
    not_met = Enum.count(term_rows, fn [_, _, _, r, _] -> String.starts_with?(label_of.(r), "✗") end)
    docs_missing = Enum.count(doc_rows, fn [_, r] -> String.starts_with?(label_of.(r), "✗") end)
    screening = case v.("screening_result") do
      "ELIGIBLE" -> ["badge-success", "✓ Eligible"]
      "REJECTED_HARD" -> ["badge-error", "✗ Rejected: a blocking term is not met"]
      "REJECTED_SOFT" -> ["badge-warning", "✗ Rejected: a waivable term is not met (can be included with a reason)"]
      "DATA_MISSING" -> ["badge-warning", "? Data missing"]
      other -> if other == "", do: "-", else: other
    end
    suggested = case v.("dd_suggested") do "" -> (if v.("screening_result") == "ELIGIBLE", do: "Pass", else: "Fail"); x -> x end

    summary_rows = [
      ["Loan ID", show.("orig_loan_id")], ["Deal", show.("deal_code")],
      ["Borrower", to_string(Map.get(application, :primary_borrower) || Map.get(application, "primary_borrower") || "-")],
      ["Loan type", show.("loan_type") <> (if secured, do: ", secured", else: ", unsecured")],
      ["Sanctioned amount", rupees.("sanctioned_amount")], ["Principal outstanding at cut-off", rupees.("pos_at_cutoff")],
      ["Rate / tenure / EMI", show.("roi_pct") <> "% / " <> show.("tenure_months") <> " months / " <> rupees.("emi")],
      ["Location", show.("district") <> ", " <> show.("state")], ["Bureau score", show.("bureau_name") <> " " <> show.("bureau_score")],
      ["Cut-off date / bank share", show.("cut_off_date") <> " / " <> show.("assigned_share_pct") <> "%"],
      ["Screening result", screening],
    ] ++ (case v.("refresh_movement") do "" -> []; m -> [["Since refresh", m <> " (cut-off " <> show.("prev_cut_off_date") <> " → " <> show.("cut_off_date") <> ")"]] end) ++ [
      ["Deal terms", "#{met} met, #{not_met} not met, #{length(term_rows) - met - not_met} not applicable or data missing"],
      ["Documents", if(docs_missing == 0, do: "All required categories present", else: "#{docs_missing} required categories missing")],
      ["Suggested DD outcome", (if suggested == "Pass", do: ["badge-success", "Pass"], else: ["badge-error", "Fail"])],
      ["", "Set by the intake from the deal terms. Change it below if your review differs."]
    ]

    form_layout = [["udfd", "udf", "udf"]]
    records = if application_id, do: [application], else: []

    table_form =
      [
        "table_form",
        %{
          title: "Due-diligence outcome",
          records: records,
          row_id: fn rec -> (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive]))) |> to_string() end,
          columns: [
            %{label: "Outcome", render: fn rec -> u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}; Map.get(u, "dd_outcome") || "Not recorded" end},
            %{label: "Suggested", render: fn _rec -> suggested end},
            %{label: "Remarks", render: fn rec -> u = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}; Map.get(u, "dd_remarks") || "-" end}
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "da_dd-" <> to_string(application_id || :new),
              layout_key: "da_dd",
              layout: form_layout,
              module_assigns: %{udv: merge_udv, application_id: application_id, product: application_product}
            ],
            on_new: fn _ctx -> %{action: :edit, module_assigns: %{udv: merge_udv, application_id: application_id, application: application, product: application_product}} end,
            on_edit: fn rec, _ctx ->
              rec_id = Map.get(rec, :id) || Map.get(rec, "id") || application_id
              %{action: :edit, module_assigns: %{udv: merge_udv, application_id: rec_id, application: rec, product: application_product}}
            end
          }
        }
      ]

    [
      [
        "da_dd",
        ["text", "Due diligence"],
        [
          "multi",
          [
            ["text", "Check the loan against the deal terms, confirm the documents, then record the outcome. Use the pool decision override only to include a soft-rejected loan in the shortlist or to leave a loan out, always with a reason. For the full rule-by-rule analysis open Insights.", [class: "text-xs text-gray-500 pb-2"]],
            ["table", ["Loan summary", [["Item", "Value"] | summary_rows]]],
            ["table", ["Deal terms and limits", [["Term", "Deal limit", "This loan", "Result", "Reason"] | term_rows]]],
            ["table", ["Documents", [["Category", "Result"] | doc_rows]]],
            table_form
          ]
        ]
      ]
    ]
  end
end

dd_encoded = dd_ast |> Macro.to_string() |> Base.encode64()

udf = %{
  "da_tape" => [
    %{"name" => "overdue_at_cutoff", "type" => "number", "label" => "overdue_at_cutoff"},
    %{"name" => "max_dpd_since_inception", "type" => "number", "label" => "max_dpd_since_inception"},
    %{"name" => "bounces_last_12m", "type" => "number", "label" => "bounces_last_12m"},
    %{"name" => "collection_mode", "type" => "options", "label" => "collection_mode", "options" => ["NACH", "Cheque", "Cash"]},
    %{"name" => "first_repayment_date", "type" => "date", "label" => "first_repayment_date"},
    %{"name" => "cersai_registration_date", "type" => "date", "label" => "cersai_registration_date"},
    %{"name" => "next_due_date", "type" => "date", "label" => "next_due_date"},
    %{"name" => "repayment_frequency", "type" => "options", "label" => "repayment_frequency", "options" => ["Monthly", "Quarterly", "Bullet"]},
    %{"name" => "current_dpd", "type" => "number", "label" => "current_dpd"},
    %{"name" => "restructured", "type" => "options", "label" => "restructured", "options" => ["Y", "N"]},
    %{"name" => "asset_classification", "type" => "text", "label" => "asset_classification"},
    %{"name" => "kyc_status", "type" => "text", "label" => "kyc_status"},
    %{"name" => "fully_disbursed", "type" => "options", "label" => "fully_disbursed", "options" => ["Y", "N"]},
    %{"name" => "ltv_at_sanction_pct", "type" => "number", "label" => "ltv_at_sanction_pct"},
    %{"name" => "case_folder", "type" => "text", "label" => "case_folder"}
  ],
  "da_system" => [
    %{"name" => "dd_suggested", "type" => "text", "label" => "DD outcome suggested by the intake"},
    %{"name" => "secured", "type" => "text", "label" => "Secured"},
    %{"name" => "tenure_months", "type" => "number", "label" => "Original tenure (months)"},
    %{"name" => "pos_at_cutoff", "type" => "number", "label" => "Principal outstanding at cut-off (Rs)"},
    %{"name" => "sanctioned_amount", "type" => "number", "label" => "Sanctioned amount (Rs)"},
    %{"name" => "roi_pct", "type" => "number", "label" => "Rate of interest %"},
    %{"name" => "emi", "type" => "number", "label" => "EMI (Rs)"},
    %{"name" => "loan_type", "type" => "text", "label" => "Loan type"},
    %{"name" => "state", "type" => "text", "label" => "State"},
    %{"name" => "district", "type" => "text", "label" => "District"},
    %{"name" => "bureau_name", "type" => "text", "label" => "Bureau"},
    %{"name" => "bureau_score", "type" => "number", "label" => "Bureau score"},
    %{"name" => "deal_code", "type" => "text", "label" => "deal_code"},
    %{"name" => "orig_loan_id", "type" => "text", "label" => "orig_loan_id"},
    %{"name" => "cut_off_date", "type" => "date", "label" => "cut_off_date"},
    %{"name" => "assigned_share_pct", "type" => "number", "label" => "assigned_share_pct"},
    %{"name" => "lim_min_mob_months", "type" => "number", "label" => "lim_min_mob_months"},
    %{"name" => "lim_max_overdue_rs", "type" => "number", "label" => "lim_max_overdue_rs"},
    %{"name" => "lim_max_dpd_history", "type" => "number", "label" => "lim_max_dpd_history"},
    %{"name" => "lim_max_bounces_12m", "type" => "number", "label" => "lim_max_bounces_12m"},
    %{"name" => "lim_min_mhp_months", "type" => "number", "label" => "lim_min_mhp_months"},
    %{"name" => "lim_max_tenure_months", "type" => "number", "label" => "lim_max_tenure_months"},
    %{"name" => "lim_max_ltv_pct", "type" => "number", "label" => "lim_max_ltv_pct"},
    %{"name" => "mob_months", "type" => "number", "label" => "mob_months"},
    %{"name" => "pos_paise", "type" => "number", "label" => "pos_paise"},
    %{"name" => "screening_result", "type" => "options", "label" => "screening_result", "options" => ["ELIGIBLE", "REJECTED_SOFT", "REJECTED_HARD", "DATA_MISSING"]},
    %{"name" => "integrity_issues", "type" => "textarea", "label" => "integrity_issues"},
    %{"name" => "failed_rules", "type" => "textarea", "label" => "failed_rules"},
    %{"name" => "fail_reasons", "type" => "textarea", "label" => "fail_reasons"},
    %{"name" => "replaces", "type" => "text", "label" => "replaces"},
    %{"name" => "superseded_by", "type" => "text", "label" => "superseded_by"},
    %{"name" => "proposed_mode", "type" => "text", "label" => "proposed_mode"},
    %{"name" => "proposed_decision", "type" => "text", "label" => "proposed_decision"},
    %{"name" => "proposed_code", "type" => "text", "label" => "proposed_code"},
    %{"name" => "proposed_reason", "type" => "textarea", "label" => "proposed_reason"},
    %{"name" => "decision_batch", "type" => "text", "label" => "decision_batch"},
    %{"name" => "decision_reason", "type" => "textarea", "label" => "decision_reason"},
    %{"name" => "bank_share_paise", "type" => "number", "label" => "bank_share_paise"},
    %{"name" => "consideration_paise", "type" => "number", "label" => "consideration_paise"}
  ],
  "da_dd" => [
    %{"name" => "dd_outcome", "type" => "options", "label" => "DD outcome", "options" => ["Pass", "Fail"]},
    %{"name" => "dd_remarks", "type" => "textarea", "label" => "DD remarks"},
    %{"name" => "pool_override", "type" => "options", "label" => "Pool decision override (optional)", "options" => ["No override", "Include", "Exclude"]},
    %{"name" => "pool_override_reason", "type" => "text", "label" => "Reason for the override (required with Include or Exclude)"}
  ]
}

application_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Eligible", "Not eligible", "Data missing", "Shortlisted", "Selected", "Not selected", "Assigned"]]]
    x -> x
  end)

application_listing_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.filter(fn [f | _] -> f in ["lender_unique_id", "primary_borrower", "branch_name", "status"] end)
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Eligible", "Not eligible", "Data missing", "Shortlisted", "Selected", "Not selected", "Assigned"]]]
    x -> x
  end)

query_udl =
  DashWeb.QueryLive.Utils.default_layout() ++
    [["notification_group", "Notification Group", ["options", ["Originator", "Credit team", "Buyer operations"]]]]

udl = %{
  "application" => application_udl,
  "application_listing" => application_listing_udl,
  "query" => query_udl
}


# One stage: the screening result, the due-diligence task and the Insights are all on the loan from the moment it is created, so nothing has to be moved by hand.
stages = [
  ["Application Creation", []],

  ["Loan Review", [
    [1, "dd_checklist", "DD checklist and outcome", "Check the loan against the deal terms and its documents. The outcome is prefilled from the screening: confirm or change it, add remarks, and mark the task done.", "verification", ["maker:role:da_task_manager"], [["Due diligence", dd_encoded]], [], "3d"]
  ]]
]
