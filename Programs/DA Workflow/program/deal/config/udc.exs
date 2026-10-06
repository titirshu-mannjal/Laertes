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
      |> LayoutUtils.attachments_at_bottom()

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
            ["text", "Credit analyst enters these values; credit head approves the Originator Evaluation task.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

policy_limits_encoded = policy_limits_ast |> Macro.to_string() |> Base.encode64()

originator_link_ast = quote do
  fn application, _user ->
    alias DashWeb.Utils.Layout, as: LayoutUtils
    application_id = Map.get(application, :id) || Map.get(application, "id")
    application_product = Map.get(application, :product) || Map.get(application, "product")

    form_layout =
      [
        ["udfd", "udf", "udf"]
      ]
      |> LayoutUtils.attachments_at_bottom()

    records = if application_id, do: [application], else: []

    table_form =
      [
        "table_form",
        %{
          title: "Originator link",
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
              inner_id: "da_originator_link-" <> to_string(application_id || :new),
              layout_key: "da_originator_link",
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
        "da_originator_link",
        ["text", "Originator link"],
        [
          "multi",
          [
            ["text", "Credit analyst records the originator's application and its Base Validation label; credit head approves the task.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

originator_link_encoded = originator_link_ast |> Macro.to_string() |> Base.encode64()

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
    %{"name" => "deal_code", "type" => "text", "label" => "Deal code"},
    %{"name" => "cut_off_date", "type" => "date", "label" => "Cut-off date"},
    %{"name" => "assigned_share_pct", "type" => "number", "label" => "Bank share %"},
    %{"name" => "dd_route", "type" => "options", "label" => "Due-diligence route", "options" => ["All loans loan-level", "One-third loan-level"]},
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
  "da_originator_link" => [
    %{"name" => "originator_application_ref", "type" => "text", "label" => "Originator application (DA Originator)"},
    %{"name" => "originator_label", "type" => "options", "label" => "Base Validation label", "options" => ["Meets base criteria", "Meets with deviations", "Does not meet"]},
    %{"name" => "originator_remarks", "type" => "textarea", "label" => "Remarks"}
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
    %{"name" => "loan_keys", "type" => "textarea", "label" => "Loan keys created for this deal, newline-separated (written by MF1)"}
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
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Active", "Completed", "Cancelled"]]]
    x -> x
  end)

query_udl =
  DashWeb.QueryLive.Utils.default_layout() ++
    [["notification_group", "Notification Group", ["options", ["[Originator Y] Ops", "[Lender X] Credit", "[Lender X] Ops"]]]]

udl = %{
  "application" => application_udl,
  "application_listing" => application_listing_udl,
  "query" => query_udl
}

# Stages are the last binding: exact stage strings, same as the RBAC keys.

stages = [
  ["Originator Evaluation", [
    [1, "originator_evaluation**", "Link originator and approve", "Credit analyst links the originator application with its Base Validation label and enters the deal terms and limits; credit head approves. Approval unlocks MF1.", "assessment", ["maker:role:da_credit_analyst", "checker:role:da_credit_head"], [["Originator link", originator_link_encoded], ["Deal terms and limits", policy_limits_encoded]], [], "2d"]
  ]],

  ["Pool Intake", [
    [1, "pool_tape_upload", "Upload pool tape", "Run 'MF1 DA Tape Intake' from MetaFlows with the pool CSV and its declared totals.", "data_capture", ["maker:role:da_buyer_ops"], [], [], "2d"]
  ]],

  ["Pool Review", [
    [1, "pool_exceptions", "Exceptions", "Review the screening results in the Pool Explorer dashboard and run 'MF3 DA Pool Decision' to preview and apply exceptions and the shortlist.", "assessment", ["maker:role:da_credit_analyst"], [], [], "3d"],
    [2, "final_pool_approval**", "Final pool approval", "Credit analyst previews the final pool; credit head approves the pool approval task for that preview code.", "assessment", ["maker:role:da_credit_analyst", "checker:role:da_credit_head"], [], [], "2d"]
  ]],

  ["Final Cut", [
    [1, "freeze_pool**", "Freeze pool", "Buyer ops runs 'MF3 DA Pool Decision' Apply final and Assign to freeze the pool and build the LMS export.", "documentation", ["maker:role:da_buyer_ops"], [], [], "1d"],
    [2, "da_agreement_executed**", "Executed DA agreement", "Buyer ops records the executed DA agreement and the originator's accounting basis.", "documentation", ["maker:role:da_buyer_ops"], [["Agreement and accounting basis", agreement_encoded]], [], "3d"],
    [3, "consideration_payment", "Consideration and UTR (optional)", "Buyer ops records the payment and UTR; credit head approves.", "documentation", ["maker:role:da_buyer_ops", "checker:role:da_credit_head"], [["Payment", payment_encoded]], [], "1d"]
  ]],

  ["Executed", []]
]
