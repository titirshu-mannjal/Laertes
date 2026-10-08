# DA Deal (Direct Assignment) UDC. Status: DRAFT, not run on Dash.
# Provenance (honest): generated from precedent blocks, not an in-place edit of the B SBL file. Form blocks are copied from
# gold_loans/udc.exs l.724-815 (scoped forms), Muthoot HF/udc.exs l.12902-13075 (payment form) and corporate_banking/company_udc.exs
# l.4029-4057 (ZIP export), edited as DA-Build-Plan.md s5.6 says. The udf/uds/udl/stages binding shape and the status-options UDL
# follow B SBL/udc.exs (l.15333, l.16149-16159). Fields, stages and tasks come from the plan s5.1-s5.5.
# Originator validation is out of scope (decision 6 Oct 2026): no Originator Review stage, no companies form, no rating deviation, no O1-O8.
# Forms marked PROVE in the plan are proved by the Dash UDC test.

policy_limits_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils
    application_id = Map.get(application, :id) || Map.get(application, "id")
    application_product = Map.get(application, :product) || Map.get(application, "product")

    form_layout =
      [
        ["udfd", "udf", "udf"]
      ]

    records = if application_id, do: [application], else: []

    table_form =
      [
        "table_form",
        %{
          title: "Deal terms and limits",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Application ID",
              render: fn rec -> Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id") || "-" end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "da_policy_limits-" <> to_string(application_id || :new),
              layout_key: "da_policy_limits",
              layout: form_layout,
              module_assigns: %{
                application_id: application_id,
                product: application_product
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  application: application,
                  product: application_product
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              rec_id = Map.get(rec, :id) || Map.get(rec, "id") || application_id
              %{
                action: :edit,
                module_assigns: %{
                  application_id: rec_id,
                  application: rec,
                  product: application_product
                }
              }
            end
          }
        }
      ]

    [
      [
        "da_policy_limits",
        ["text", "Deal terms and limits"],
        [
          "multi",
          [
            ["text", "Credit analyst enters these values; credit head approves the task. MF1 does not run until it is approved.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

policy_limits_encoded = policy_limits_ast |> Macro.to_string() |> Base.encode64()

agreement_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils
    application_id = Map.get(application, :id) || Map.get(application, "id")
    application_product = Map.get(application, :product) || Map.get(application, "product")

    form_layout =
      [
        ["udfd", "udf", "udf"],
        ["attachments", "Attachments", "files"]
      ]
      |> LayoutUtils.attachments_at_bottom()

    records = if application_id, do: [application], else: []

    table_form =
      [
        "table_form",
        %{
          title: "Agreement and accounting basis",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Application ID",
              render: fn rec -> Map.get(rec, :lender_unique_id) || Map.get(rec, "lender_unique_id") || "-" end
            }
          ],
          form: %{
            action_form: [
              target_module: DashWeb.ProductApplicationLive.FormComponent,
              inner_id: "da_agreement-" <> to_string(application_id || :new),
              layout_key: "da_agreement",
              layout: form_layout,
              module_assigns: %{
                application_id: application_id,
                product: application_product
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application_id,
                  application: application,
                  product: application_product
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              rec_id = Map.get(rec, :id) || Map.get(rec, "id") || application_id
              %{
                action: :edit,
                module_assigns: %{
                  application_id: rec_id,
                  application: rec,
                  product: application_product
                }
              }
            end
          }
        }
      ]

    [
      [
        "da_agreement",
        ["text", "Agreement and accounting basis"],
        [
          "multi",
          [
            ["text", "Buyer ops enters the agreement and accounting basis and attaches the executed agreement.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

agreement_encoded = agreement_ast |> Macro.to_string() |> Base.encode64()


payment_ast = quote do
  fn application, _user ->
    alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers
    alias DashWeb.Utils.Layout, as: LayoutUtils

    disbursal_details =
      Map.get(application, :disbursal_details) ||
        Map.get(application, "disbursal_details")
    disbursal_details_udv = fn changeset ->
      Ecto.Changeset.validate_required(
        changeset,
        [:disbursal_date, :disbursal_amount],
        message: "This field is required!"
      )
      |> then(fn cs ->
        udfd = Ecto.Changeset.get_field(cs, :udfd) || %{}
        udf_required_fields = ["UTR Number*"]
        Enum.reduce(udf_required_fields, cs, fn field_name, acc ->
          if Map.get(udfd, field_name) in [nil, "", []],
            do: Ecto.Changeset.add_error(acc, :udfd, "#{field_name} is required"),
            else: acc
        end)
      end)
    end

    disbursal_udf_defs = [
      %{"name" => "UTR Number*", "type" => "text"},
      %{"name" => "debit_account_last4", "type" => "text", "label" => "Debit account (last 4)"}
    ]
    disbursal_udf_map =
      Enum.map(disbursal_udf_defs, fn %{"name" => name} = defn ->
        type =
          case Map.get(defn, "type") do
            "options" -> ["options", Map.get(defn, "options", [])]
            nil -> "text"
            other -> other
          end
        [name, Map.get(defn, "label", name), type]
      end)

    records =
      case disbursal_details do
        nil -> []
        list when is_list(list) -> list
        record -> [record]
      end

    format_money = fn value ->
      case value do
        %Money{} = money -> Money.to_string(money)
        %{amount: amount} -> to_string(amount)
        %{"amount" => amount} -> to_string(amount)
        nil -> "-"
        other -> to_string(other)
      end
    end

    format_date = fn value ->
      case value do
        %Date{} = date -> Date.to_string(date)
        %NaiveDateTime{} = nd -> Date.to_string(NaiveDateTime.to_date(nd))
        value when is_binary(value) -> value
        _ -> "-"
      end
    end
    disbursal_details_layout =
      DashWeb.DisbursalDetailsLive.Utils.default_layout()
      |> Enum.filter(fn [field | _] ->
        field in [
          "disbursal_date", "disbursal_amount", "udfd", "attachments"
        ]
      end)
      |> Enum.map(fn
        ["udfd" = f, l, ["map", _t]] ->
          [f, l, ["map", disbursal_udf_map]]
        x ->
          x
      end)
      |> then(fn layout ->
        has_udfd = Enum.any?(layout, fn [field | _] -> field == "udfd" end)
        if has_udfd do
          layout
        else
          udfd_row = ["udfd", "UDF / Additional fields", ["map", disbursal_udf_map]]
          layout ++ [udfd_row]
        end
      end)
      |> LayoutUtils.attachments_at_bottom()
    table_form =
      [
        "table_form",
        %{
          title: "Disbursal Details",
          records: records,
          row_id: fn rec ->
            (Map.get(rec, :id) || Map.get(rec, "id") || to_string(System.unique_integer([:positive])))
            |> to_string()
          end,
          columns: [
            %{
              label: "Disbursal Date",
              render: fn rec -> format_date.(Map.get(rec, :disbursal_date) || Map.get(rec, "disbursal_date")) end
            },
            %{
              label: "Disbursal Amount",
              render: fn rec -> format_money.(Map.get(rec, :disbursal_amount) || Map.get(rec, "disbursal_amount")) end
            },
            %{
              label: "UTR Number*",
              render: fn rec ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                Map.get(udfd, "UTR Number*") || "-"
              end
            },
            Dash.Applications.Helpers.Tasks.AttachmentHelpers.column("disbursal_details")
          ],
          form: %{
            action_form: [
              target_module: DashWeb.DisbursalDetailsLive.FormComponent,
              inner_id: "disbursal-details-" <> to_string(application.id || :new),
              layout_key: "disbursal_details_layout",
              layout: disbursal_details_layout,
              module_assigns: %{
                application_id: application.id,
                udv: disbursal_details_udv,
                udf: disbursal_udf_defs
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :new,
                module_assigns: %{
                  application_id: application.id,
                  udv: disbursal_details_udv,
                  udf: disbursal_udf_defs
                }
              }
            end,
            on_edit: fn rec, _ctx ->
              %{
                action: :edit,
                module_assigns: %{
                  application_id: application.id,
                  disbursal_details: rec,
                  udv: disbursal_details_udv,
                  udf: disbursal_udf_defs
                }
              }
            end
          }
        }
      ]
    content_items =
      [
        ["text", "Buyer ops records the payment and UTR; credit head approves. Enter the last 4 digits of the debit account only.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]

    [
      [
        "disbursal-details",
        ["text", "Disbursal Details"],
        [
          "multi",
          content_items
        ]
      ]
    ]
  end
end

payment_encoded = payment_ast |> Macro.to_string() |> Base.encode64()

uds = %{}

udf = %{
  "da_policy_limits" => [
    %{"name" => "cut_off_date", "type" => "date", "label" => "Cut-off date"},
    %{"name" => "assigned_share_pct", "type" => "number", "label" => "Bank share %"},
    %{"name" => "lim_min_mob_months", "type" => "number", "label" => "Min months on book"},
    %{"name" => "lim_max_overdue_rs", "type" => "number", "label" => "Max overdue at cut-off (₹)"},
    %{"name" => "lim_max_dpd_history", "type" => "number", "label" => "Max days past due in history"},
    %{"name" => "lim_max_bounces_12m", "type" => "number", "label" => "Max bounces in 12 months"},
    %{"name" => "lim_min_mhp_months", "type" => "number", "label" => "Min months from CERSAI registration (tenure over 24 months)"},
    %{"name" => "lim_max_tenure_months", "type" => "number", "label" => "Max original tenure (months)"},
    %{"name" => "lim_max_ltv_pct", "type" => "number", "label" => "Max LTV at sanction %"}
  ],
  "da_agreement" => [
    %{"name" => "agreement_amount_rs", "type" => "number", "label" => "Agreement amount (₹)"},
    %{"name" => "agreement_execution_date", "type" => "date", "label" => "Execution date"},
    %{"name" => "stamp_reference", "type" => "text", "label" => "Stamp reference"},
    %{"name" => "day_count_basis", "type" => "options", "label" => "Day-count basis", "options" => ["Act/Act", "Act/365", "30/360"]},
    %{"name" => "appropriation_order", "type" => "options", "label" => "Appropriation order", "options" => ["PIC", "IPC", "CIP"]},
    %{"name" => "charges_split_note", "type" => "textarea", "label" => "Charges split"}
  ],
  "da_system" => [
    %{"name" => "pool_rows_declared", "type" => "number", "label" => "Declared rows"},
    %{"name" => "pool_pos_declared_rs", "type" => "number", "label" => "Declared POS (₹)"},
    %{"name" => "shortlist_preview_code", "type" => "text", "label" => "Preview code"},
    %{"name" => "final_preview_code", "type" => "text", "label" => "Preview code"},
    %{"name" => "shortlist_preview_count", "type" => "number", "label" => "shortlist_preview_count"},
    %{"name" => "final_preview_count", "type" => "number", "label" => "final_preview_count"},
    %{"name" => "shortlist_preview_pos_paise", "type" => "number", "label" => "shortlist_preview_pos_paise"},
    %{"name" => "final_preview_pos_paise", "type" => "number", "label" => "final_preview_pos_paise"},
    %{"name" => "selected_count", "type" => "number", "label" => "Selected loans"},
    %{"name" => "selected_pos_paise", "type" => "number", "label" => "Selected POS (paise)"},
    %{"name" => "consideration_paise", "type" => "number", "label" => "Consideration (paise)"},
    %{"name" => "retained_pct", "type" => "number", "label" => "Originator retained %"},
    %{"name" => "lms_export_rows", "type" => "number", "label" => "Export rows"},
    %{"name" => "lms_export_version", "type" => "number", "label" => "Export version"},
    %{"name" => "lms_export_pos_paise", "type" => "number", "label" => "Export POS (paise)"},
    %{"name" => "lms_export_sha256", "type" => "text", "label" => "Export SHA-256"},
    %{"name" => "mf_run_lock", "type" => "text", "label" => "Active MetaFlow run"},
    %{"name" => "loan_keys", "type" => "textarea", "label" => "Loan keys created for this deal, newline-separated (written by MF1)"},
    %{"name" => "pool_loaded_count", "type" => "number", "label" => "Loans loaded"},
    %{"name" => "pool_loaded_pos_paise", "type" => "number", "label" => "Loaded POS (paise)"},
    %{"name" => "pool_eligible_count", "type" => "number", "label" => "Eligible loans"},
    %{"name" => "pool_eligible_pos_paise", "type" => "number", "label" => "Eligible POS (paise)"},
    %{"name" => "pool_soft_count", "type" => "number", "label" => "Soft-rejected loans"},
    %{"name" => "pool_soft_pos_paise", "type" => "number", "label" => "Soft-rejected POS (paise)"},
    %{"name" => "pool_hard_count", "type" => "number", "label" => "Hard-rejected loans"},
    %{"name" => "pool_hard_pos_paise", "type" => "number", "label" => "Hard-rejected POS (paise)"},
    %{"name" => "pool_missing_count", "type" => "number", "label" => "Data-missing loans"},
    %{"name" => "pool_missing_pos_paise", "type" => "number", "label" => "Data-missing POS (paise)"},
    %{"name" => "pool_docs_loans", "type" => "number", "label" => "Loans with documents"},
    %{"name" => "shortlisted_count", "type" => "number", "label" => "Shortlisted loans"},
    %{"name" => "shortlisted_pos_paise", "type" => "number", "label" => "Shortlisted POS (paise)"}
  ],
  "disbursal_details" => [
    %{"name" => "UTR Number*", "type" => "text"},
    %{"name" => "debit_account_last4", "type" => "text", "label" => "Debit account (last 4)"}
  ]
}

application_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Active", "Completed", "Cancelled"]]]
    x -> x
  end)

application_listing_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.filter(fn [f | _] -> f in ["lender_unique_id", "primary_borrower", "branch_name", "status"] end)
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Active", "Completed", "Cancelled"]]]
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

# Stages are the last binding: exact stage strings, same as the RBAC keys.

pool_preview_ast = quote do
  fn application, _user ->
    # Pool screening preview on the "Shortlist and final pool" task. Built live when the task opens, from this deal's DA Pool Loans
    # (same grouping and reasons as the Deal Insights view in actions/deal/da_deal_pool_results.exs): approved, soft rejected,
    # hard rejected, with the term each loan missed and why. Coloured cells use the Insights badge classes.
    pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
    deal_code = to_string(Map.get(application, :lender_unique_id) || Map.get(application, "lender_unique_id") || "")
    originator = to_string(Map.get(application, :branch_name) || Map.get(application, "branch_name") || "")
    text = fn u, k -> case Map.get(u || %{}, k) do nil -> ""; v -> v |> to_string() |> String.trim() end end
    rupees = fn n ->
      n = round(n)
      digits = Integer.to_string(abs(n))
      {head, tail} = if String.length(digits) > 3, do: String.split_at(digits, -3), else: {"", digits}
      head = head |> String.reverse() |> String.replace(~r/(\d{2})(?=\d)/, "\\1,") |> String.reverse()
      "Rs " <> (if n < 0, do: "-", else: "") <> (if head == "", do: tail, else: head <> "," <> tail)
    end
    pos_of = fn u ->
      case Float.parse(text.(u, "pos_paise")) do
        {p, _} -> p / 100
        :error -> case Float.parse(text.(u, "pos_at_cutoff")) do {r, _} -> r; :error -> 0.0 end
      end
    end
    rule_names = %{
      "L1" => "Overdue at cut-off", "L2" => "Max DPD since inception", "L3" => "Holding period from CERSAI", "L3A" => "Seasoning (months on book)",
      "L4" => "Original tenure", "L6" => "Monthly repayment", "L7" => "Restructured", "L8" => "Standard asset", "L9" => "KYC verified",
      "L11" => "Fully disbursed", "L13" => "Live loan (POS above zero)", "S1" => "CERSAI registration", "S2" => "LTV at sanction", "BN" => "Bounces in 12 months"
    }
    reason_text = fn u ->
      text.(u, "fail_reasons")
      |> String.split(";", trim: true)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&String.starts_with?(&1, "S1/S2: N/A"))
      |> Enum.map(fn r -> String.replace(r, ~r/^([A-Z0-9]+) \((HARD|SOFT)\) /, "\\1: ") end)
      |> Enum.join("; ")
    end
    loans =
      case Dash.Applications.list_applications(%{filters: [%{field: :branch_name, op: :==, value: originator}], page_size: 1000}) do
        {:ok, {apps, _meta}} ->
          apps
          |> Enum.filter(fn a -> to_string(a.product_id) == pool_product_id and a.archived != true and text.(a.udfd, "deal_code") == deal_code end)
          |> Enum.sort_by(fn a -> text.(a.udfd, "orig_loan_id") end)
        _ -> []
      end
    group_of = fn a ->
      case text.(a.udfd, "screening_result") do
        "ELIGIBLE" -> :approved
        "REJECTED_SOFT" -> :soft
        "REJECTED_HARD" -> :hard
        _ -> :missing
      end
    end
    groups = Enum.group_by(loans, group_of)
    badge = %{approved: ["badge-success", "✓ Approved"], soft: ["badge-warning", "Soft rejected"], hard: ["badge-error", "✗ Hard rejected"], missing: ["badge-warning", "? Data missing"]}
    row = fn a ->
      u = a.udfd || %{}
      failed = text.(u, "failed_rules") |> String.split(";", trim: true) |> Enum.map(&String.trim/1)
      terms = if failed == [], do: "-", else: failed |> Enum.map(fn r -> r <> " " <> Map.get(rule_names, r, "") end) |> Enum.join(", ")
      dd = case text.(u, "dd_outcome") do "Pass" -> ["badge-success", "Pass"]; "Fail" -> ["badge-error", "Fail"]; _ -> "Not recorded" end
      # "Open loan" link (same button_link cell as Ardent's deviation link and MF1's run summary) to this DA Pool Loan's page.
      open_link = ["button_link", "Open loan", "/products/#{pool_product_id}/applications/#{a.id}"]
      [text.(u, "orig_loan_id"), to_string(a.primary_borrower || "-"), rupees.(pos_of.(u)), Map.get(badge, group_of.(a)), terms, (case reason_text.(u) do "" -> "-"; r -> r end), dd, open_link]
    end
    header = ["Loan ID", "Borrower", "Principal outstanding", "Result", "Terms not met", "Reason", "DD outcome", ""]
    count = fn key -> length(Map.get(groups, key, [])) end
    pos_sum = fn key -> Map.get(groups, key, []) |> Enum.map(fn a -> pos_of.(a.udfd) end) |> Enum.sum() end
    group_table = fn key, title ->
      rows = Enum.map(Map.get(groups, key, []), row)
      ["table", ["#{title} (#{count.(key)})", [header | (if rows == [], do: [["No loans", "", "", "", "", "", "", ""]], else: rows)]]]
    end
    summary_rows =
      ([{:approved, "Approved"}, {:soft, "Soft rejected (waivable: can be included with a reason)"}, {:hard, "Hard rejected (blocking: cannot be bought)"}] ++
         (if count.(:missing) > 0, do: [{:missing, "Data missing"}], else: []))
      |> Enum.map(fn {k, label} -> [Map.get(badge, k), label, Integer.to_string(count.(k)), rupees.(pos_sum.(k))] end)
    summary_rows = summary_rows ++ [["", "Total", Integer.to_string(length(loans)), rupees.(Enum.sum(Enum.map(loans, fn a -> pos_of.(a.udfd) end)))]]

    body =
      if loans == [] do
        [["text", "No pool loans yet for #{deal_code}. Run 'DA Tape and Documents Intake' in Pool Intake first."]]
      else
        [
          ["text", "Screening of every loan in #{deal_code} against the deal terms. Use 'Open loan' to go to a loan's due-diligence review, Insights and documents.", [class: "text-xs text-gray-500 pb-2"]],
          ["table", ["Pool screening summary", [["", "Group", "Loans", "Principal outstanding"] | summary_rows]]],
          group_table.(:approved, "Approved loans"),
          group_table.(:soft, "Soft rejected loans"),
          group_table.(:hard, "Hard rejected loans")
        ] ++
          (if count.(:missing) > 0, do: [group_table.(:missing, "Loans with missing data")], else: []) ++
          [["text", "Next: run 'DA Pool Decision' in MetaFlows with this Deal ID, mode 'Preview shortlist'. Soft rejected loans can be included there with a reason; hard rejected loans cannot."]]
      end

    [["da_pool_preview", ["text", "Pool screening preview"], ["multi", body]]]
  end
end

pool_preview_encoded = pool_preview_ast |> Macro.to_string() |> Base.encode64()

stages = [
  ["Application Creation", []],

  ["Pool Intake", [
    [1, "deal_terms_limits**", "Set deal terms and limits", "Credit analyst enters the cut-off date, the bank share and the loan screening limits; credit head approves. Approval unlocks the pool upload.", "assessment", ["maker:role:da_task_manager", "checker:role:da_task_manager"], [["Deal terms and limits", policy_limits_encoded]], [], "2d"],
    [2, "pool_tape_upload", "Upload pool tape", "In MetaFlows, run 'DA Tape and Documents Intake' with the Deal ID, the pool tape CSV, the loan documents ZIP, and the number of loans and total principal outstanding in the tape. Loans and their documents load in one run.", "data_capture", ["maker:role:da_task_manager"], [], [], "2d"]
  ]],

  ["Pool Review", [
    [1, "pool_decisions**", "Shortlist and final pool", "In MetaFlows, run 'DA Pool Decision': preview and apply the shortlist, then preview and apply the final pool. Each preview creates an approval task for the credit head. Tick this task once the final pool is applied.", "assessment", ["maker:role:da_task_manager"], [["Pool screening preview", pool_preview_encoded]], [], "5d"]
  ]],

  ["Final Cut", [
    [1, "da_agreement_executed**", "Executed DA agreement", "Buyer ops records the executed DA agreement and the originator's accounting basis.", "documentation", ["maker:role:da_task_manager"], [["Agreement and accounting basis", agreement_encoded]], [], "3d"],
    [2, "consideration_payment**", "Consideration and UTR", "Buyer ops records the payment and UTR; credit head approves. The LMS export cannot be built before this is approved.", "documentation", ["maker:role:da_task_manager", "checker:role:da_task_manager"], [["Payment", payment_encoded]], [], "2d"],
    [3, "lms_export**", "Build LMS export", "Buyer ops runs 'DA Pool Decision' in mode Assign. The export file appears in Documents. Tick this task once it is built and downloaded.", "documentation", ["maker:role:da_task_manager"], [], [], "1d"]
  ]]
]
