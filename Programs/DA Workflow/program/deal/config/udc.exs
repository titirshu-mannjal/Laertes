# DA Deal (Direct Assignment) UDC. Status: DRAFT, not run on Dash.
# Provenance (honest): generated from precedent blocks, not an in-place edit of the B SBL file. Form blocks are copied from
# gold_loans/udc.exs l.724-815 (scoped forms), Muthoot HF/udc.exs l.12902-13075 (payment form) and corporate_banking/company_udc.exs
# l.4029-4057 (ZIP export), edited as DA-Build-Plan.md s5.6 says. The udf/uds/udl/stages binding shape and the status-options UDL
# follow B SBL/udc.exs (l.15333, l.16149-16159). Fields, stages and tasks come from the plan s5.1-s5.5.
# Originator validation is out of scope (decision 6 Oct 2026): no Originator Review stage, no companies form, no rating deviation, no O1-O8.
# Forms marked PROVE in the plan are proved by the Dash UDC test.

policy_limits_ast = quote do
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
              module_assigns: %{udv: merge_udv, 
                application_id: application_id,
                product: application_product
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :edit,
                module_assigns: %{udv: merge_udv, 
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
                module_assigns: %{udv: merge_udv, 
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
            ["text", "The credit analyst enters these values and the credit head approves the task; the tape upload stays blocked until then. When a refreshed tape is loaded later, its cut-off comes from the tape and these limits stay as approved.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

policy_limits_encoded = policy_limits_ast |> Macro.to_string() |> Base.encode64()

selection_criteria_ast = quote do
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
          title: "Shortlist criteria",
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
              inner_id: "da_selection-" <> to_string(application_id || :new),
              layout_key: "da_selection",
              layout: form_layout,
              module_assigns: %{udv: merge_udv, 
                application_id: application_id,
                product: application_product
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :edit,
                module_assigns: %{udv: merge_udv, 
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
                module_assigns: %{udv: merge_udv, 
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
        "da_selection",
        ["text", "Shortlist criteria"],
        [
          "multi",
          [
            ["text", "How big the pool should be and how spread out. The approved deal terms have already removed the loans that fail them, so set only the amount and the state limit here. After saving, run 'DA Pool Decision' with this deal and mode 'Preview shortlist': approved loans are taken in the chosen order until the target is reached, without any state going over its limit. See the result in buttons 4 and 5.", [class: "text-xs text-gray-500 pb-2"]],
            table_form
          ]
        ]
      ]
    ]
  end
end

selection_criteria_encoded = selection_criteria_ast |> Macro.to_string() |> Base.encode64()

agreement_ast = quote do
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
              module_assigns: %{udv: merge_udv, 
                application_id: application_id,
                product: application_product
              }
            ],
            on_new: fn _ctx ->
              %{
                action: :edit,
                module_assigns: %{udv: merge_udv, 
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
                module_assigns: %{udv: merge_udv, 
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
            ["text", "Enter the agreement amount, execution date, stamp reference and the accounting basis, and attach the signed agreement.", [class: "text-xs text-gray-500 pb-2"]],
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
        ["text", "Enter the payment date, amount and UTR. For the debit account enter only the last 4 digits.", [class: "text-xs text-gray-500 pb-2"]],
        table_form
      ]

    [
      [
        "disbursal-details",
        ["text", "Consideration payment"],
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
  "da_selection" => [
    %{"name" => "sel_target_pool_rs", "type" => "number", "label" => "Target pool amount, Rs (leave blank to take every loan that qualifies)"},
    %{"name" => "sel_max_state_pct", "type" => "number", "label" => "Largest share one state may have, % of the pool (leave blank for no limit)"},
    %{"name" => "sel_order", "type" => "options", "label" => "If more loans qualify than the target, take first", "options" => ["Lowest current DPD", "Highest seasoning", "Lowest LTV", "Highest principal outstanding"]}
  ],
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

pool_view_ast = quote do
  fn application, _user ->
    # Views on the "Shortlist and final pool" task, built live when a button is opened, from this deal's DA Pool Loans.
    # One code base, four buttons (view = "screening" | "changes" | "proposal_in" | "proposal_out"), so each screen stays short.
    # Grouping and reasons match the Deal Insights (actions/deal/da_deal_pool_results.exs). Badge cells give the colours.
    view = "__VIEW__"
    pool_product_id = "34186813-79d8-4e83-a4ae-42492b60f5b6"
    deal_code = to_string(Map.get(application, :lender_unique_id) || Map.get(application, "lender_unique_id") || "")
    originator = to_string(Map.get(application, :branch_name) || Map.get(application, "branch_name") || "")
    deal_udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}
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
      "L11" => "Fully disbursed", "L13" => "Live loan (POS above zero)", "S1" => "CERSAI registration", "S2" => "LTV at sanction", "BN" => "Bounces in 12 months", "RT" => "In refreshed tape"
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
      # Read the deal's own loans by ID (loan_keys written by the intake), 200 at a time: scales to 1,000-loan books.
      (fn ->
        keys = deal_udfd |> Map.get("loan_keys") |> to_string() |> String.split("\n", trim: true) |> Enum.map(&String.trim/1)
        if keys == [] do
          case Dash.Applications.list_applications(%{filters: [%{field: :branch_name, op: :==, value: originator}], page_size: 1000}) do
            {:ok, {apps, _}} -> apps
            _ -> []
          end
        else
          keys |> Enum.chunk_every(200) |> Enum.flat_map(fn chunk ->
            case Dash.Applications.list_applications(%{filters: [%{field: :lender_unique_id, op: :in, value: chunk}], page_size: 1000}) do
              {:ok, {apps, _}} -> apps
              _ -> []
            end
          end)
        end
      end).()
      |> then(fn apps -> {:ok, {apps, nil}} end)
      |> case do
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
    # Only loans in the latest tape take part in screening and selection; loans the originator removed appear only in the change review.
    in_tape = fn a -> text.(a.udfd, "refresh_movement") != "Not in refreshed tape" end
    removed = Enum.reject(loans, in_tape)
    loans_all = loans
    loans = Enum.filter(loans, in_tape)
    groups = Enum.group_by(loans, group_of)
    refreshed? = Enum.any?(loans_all, fn a -> text.(a.udfd, "refresh_movement") != "" end)
    cut_off = text.(deal_udfd, "cut_off_date")
    open_link = fn a -> ["button_link", "Open loan", "/products/#{pool_product_id}/applications/#{a.id}"] end
    count = fn key -> length(Map.get(groups, key, [])) end
    pos_sum = fn list -> list |> Enum.map(fn a -> pos_of.(a.udfd) end) |> Enum.sum() end
    dd_cell = fn u -> case text.(u, "dd_outcome") do "Pass" -> ["badge-success", "Pass"]; "Fail" -> ["badge-error", "Fail"]; _ -> "Not recorded" end end
    since = fn u -> case text.(u, "refresh_movement") do "" -> (if text.(u, "added_at_refresh") == "Yes", do: "Added at refresh", else: "-"); m -> m end end
    note = fn t -> ["text", t, [class: "text-xs text-gray-500 pb-2"]] end
    removed_note =
      if removed == [], do: [],
      else: [note.("#{length(removed)} loan(s) removed by the originator from the refreshed tape (#{removed |> Enum.map(&text.(&1.udfd, "orig_loan_id")) |> Enum.join(", ")}) are not counted here; see '2 · Changes since first upload'.")]

    change_blocks = fn ->
      # The change review covers every loan of the deal, including loans removed from the refreshed tape.
      loans = loans_all
      refreshed = Enum.filter(loans, fn a -> text.(a.udfd, "refresh_movement") != "" or text.(a.udfd, "added_at_refresh") == "Yes" end)
      if refreshed == [] do
        []
      else
        first = fn u, k -> case text.(u, "first_" <> k) do "" -> text.(u, "prev_" <> k); v -> v end end
        movement_of = fn a -> case text.(a.udfd, "refresh_movement") do "" -> "Added at refresh"; m -> m end end
        to_paise = fn v -> case Float.parse(v) do {n, _} -> n / 100; :error -> nil end end
        result_badge = fn
          "ELIGIBLE" -> ["badge-success", "Eligible"]
          "REJECTED_SOFT" -> ["badge-warning", "Soft rejected"]
          "REJECTED_HARD" -> ["badge-error", "Hard rejected"]
          "" -> "-"
          other -> other
        end
        move_badge = %{
          "Newly rejected" => ["badge-error", "Newly rejected"], "Not in refreshed tape" => ["badge-error", "Not in refreshed tape"],
          "Closed or prepaid" => ["badge-info", "Closed or prepaid"], "Added at refresh" => ["badge-info", "Added at refresh"],
          "Now eligible" => ["badge-success", "Now eligible"], "Still eligible" => ["badge-success", "Still eligible"], "Still rejected" => ["badge-warning", "Still rejected"]
        }
        order = ["Newly rejected", "Not in refreshed tape", "Closed or prepaid", "Added at refresh", "Now eligible", "Still eligible", "Still rejected"]
        groups_m = Enum.group_by(loans, movement_of)
        # A loan dropped from the refreshed tape was never updated, so its current figures are still its first-upload figures.
        pos_before = fn a -> to_paise.(first.(a.udfd, "pos_paise")) || pos_of.(a.udfd) end
        sum_r = fn list, f -> list |> Enum.map(f) |> Enum.reject(&is_nil/1) |> Enum.sum() end
        cut_from = loans |> Enum.map(fn a -> first.(a.udfd, "cut_off_date") end) |> Enum.reject(&(&1 == "")) |> Enum.min(fn -> "-" end)
        cut_to = text.(deal_udfd, "cut_off_date")

        glance =
          order
          |> Enum.filter(&Map.has_key?(groups_m, &1))
          |> Enum.map(fn m ->
            l = Map.get(groups_m, m)
            before = sum_r.(l, pos_before)
            now = if m == "Not in refreshed tape", do: 0, else: sum_r.(l, fn a -> pos_of.(a.udfd) end)
            [Map.get(move_badge, m, m), Integer.to_string(length(l)), (if m == "Added at refresh", do: "-", else: rupees.(before)), rupees.(now)]
          end)

        # Only the figures that changed, in plain words.
        figures = [{"overdue_at_cutoff", "Overdue", :rs}, {"current_dpd", "DPD", :n}, {"max_dpd_since_inception", "Max DPD", :n}, {"bounces_last_12m", "Bounces", :n}]
        fmt = fn v, kind -> case {kind, Float.parse(v)} do {:rs, {n, _}} -> rupees.(n); {_, {n, _}} -> n |> round() |> Integer.to_string(); _ -> (if v == "", do: "-", else: v) end end
        risk_changes = fn a ->
          u = a.udfd
          for {k, label, kind} <- figures, b = first.(u, k), b != "", n = text.(u, k), Float.parse(b) != Float.parse(n), do: "#{label} #{fmt.(b, kind)} → #{fmt.(n, kind)}"
        end
        what_changed = fn a ->
          u = a.udfd
          case movement_of.(a) do
            "Not in refreshed tape" -> "Removed by the originator from the refreshed tape"
            "Added at refresh" -> "New loan in the refreshed tape"
            "Closed or prepaid" -> "Principal outstanding #{rupees.(pos_before.(a) || 0)} → Rs 0"
            _ -> case risk_changes.(a) do [] -> "Principal outstanding #{rupees.(pos_before.(a) || 0)} → #{rupees.(pos_of.(u))}"; l -> Enum.join(l, " · ") end
          end
        end
        open_link = fn a -> ["button_link", "Open loan", "/products/#{pool_product_id}/applications/#{a.id}"] end
        changed_result = Enum.filter(loans, fn a -> movement_of.(a) in ["Newly rejected", "Now eligible", "Closed or prepaid", "Not in refreshed tape", "Added at refresh"] end) |> Enum.sort_by(fn a -> {Enum.find_index(order, &(&1 == movement_of.(a))), text.(a.udfd, "orig_loan_id")} end)
        result_rows = Enum.map(changed_result, fn a ->
          u = a.udfd
          [text.(u, "orig_loan_id"), Map.get(move_badge, movement_of.(a), movement_of.(a)), (if movement_of.(a) == "Added at refresh", do: "-", else: result_badge.(first.(u, "screening_result"))), result_badge.(text.(u, "screening_result")), what_changed.(a), (case reason_text.(u) do "" -> "-"; r -> r end), open_link.(a)]
        end)
        steady = Enum.filter(loans, fn a -> movement_of.(a) in ["Still eligible", "Still rejected"] end)
        risk_rows = for a <- steady, rc = risk_changes.(a), rc != [], do: [text.(a.udfd, "orig_loan_id"), Map.get(move_badge, movement_of.(a)), result_badge.(text.(a.udfd, "screening_result")), Enum.join(rc, " · "), open_link.(a)]
        repaid = sum_r.(steady, pos_before) - sum_r.(steady, fn a -> pos_of.(a.udfd) end)
        routine = "#{length(steady) - length(risk_rows)} loans changed only through scheduled repayments: principal outstanding down by #{rupees.(repaid)} in total."


        [
          ["table", ["Changes since the first upload: cut-off #{cut_from} → #{cut_to}", [["Change", "Loans", "Principal outstanding before", "Principal outstanding now"] | glance]]],
          ["table", ["Loans whose result changed (#{length(result_rows)})", [["Loan ID", "Change", "Before", "Now", "What changed", "Reason now", ""] | (if result_rows == [], do: [["None", "", "", "", "", "", ""]], else: result_rows)]]],
          ["table", ["Other loans with changed risk figures (#{length(risk_rows)})", [["Loan ID", "Status", "Result", "What changed", ""] | (if risk_rows == [], do: [["None", "", "", "", ""]], else: risk_rows)] ++ [[routine, "", "", "", ""]]]]
        ]
      end
    end

    # ---- 1 · Pool screening ----
    screening_view = fn ->
      if loans == [] do
        [note.("No loans yet. Run 'DA Tape and Documents Intake' for #{deal_code}; the loans appear here when the run completes.")]
      else
        hdr_rows = fn key, with_reason ->
          (if with_reason, do: ["Loan ID", "Borrower", "Principal outstanding", "Reason", "DD outcome"], else: ["Loan ID", "Borrower", "Principal outstanding", "DD outcome"]) ++
            (if refreshed?, do: ["Since refresh"], else: []) ++ [""]
          |> then(fn h ->
            rows =
              Map.get(groups, key, [])
              |> Enum.map(fn a ->
                u = a.udfd
                base = [text.(u, "orig_loan_id"), to_string(a.primary_borrower || "-"), rupees.(pos_of.(u))]
                base = if with_reason, do: base ++ [(case reason_text.(u) do "" -> "-"; r -> r end)], else: base
                base ++ [dd_cell.(u)] ++ (if refreshed?, do: [since.(u)], else: []) ++ [open_link.(a)]
              end)
            [h | (if rows == [], do: [["No loans" | List.duplicate("", length(h) - 1)]], else: rows)]
          end)
        end
        summary = [
          [badge.approved, "Can be bought", Integer.to_string(count.(:approved)), rupees.(pos_sum.(Map.get(groups, :approved, [])))],
          [badge.soft, "Can be included only with a reason", Integer.to_string(count.(:soft)), rupees.(pos_sum.(Map.get(groups, :soft, [])))],
          [badge.hard, "Cannot be bought", Integer.to_string(count.(:hard)), rupees.(pos_sum.(Map.get(groups, :hard, [])))]
        ] ++ (if count.(:missing) > 0, do: [[badge.missing, "Correct the tape row and reload", Integer.to_string(count.(:missing)), rupees.(pos_sum.(Map.get(groups, :missing, [])))]], else: []) ++
          [["", "Total in the latest tape", Integer.to_string(length(loans)), rupees.(pos_sum.(loans))]]
        [note.("Every loan in the latest tape (cut-off #{cut_off}) checked against the approved deal terms. Open a loan for its due-diligence review.")] ++
          removed_note ++
          [["table", ["Screening result", [["Result", "Meaning", "Loans", "Principal outstanding"] | summary]]],
           ["table", ["Approved (#{count.(:approved)})", hdr_rows.(:approved, false)]],
           ["table", ["Soft rejected (#{count.(:soft)})", hdr_rows.(:soft, true)]],
           ["table", ["Hard rejected (#{count.(:hard)})", hdr_rows.(:hard, true)]]] ++
          (if count.(:missing) > 0, do: [["table", ["Data missing (#{count.(:missing)})", hdr_rows.(:missing, true)]]], else: [])
      end
    end

    # ---- 4 · Proposal: loans in / 5 · Proposal: loans out ----
    # The latest proposal from DA Pool Decision: the final pool once one is previewed, otherwise the shortlist.
    {stage_key, stage_label} = if text.(deal_udfd, "final_preview_code") != "", do: {"final", "Final pool"}, else: {"shortlist", "Shortlist"}
    code = text.(deal_udfd, stage_key <> "_preview_code")
    mine = Enum.filter(loans, fn a -> code != "" and text.(a.udfd, "proposed_code") == code end)
    ins = Enum.filter(mine, fn a -> text.(a.udfd, "proposed_decision") in ["Shortlisted", "Selected"] end)
    outs = mine -- ins
    applied_status = if stage_key == "final", do: "Selected", else: "Shortlisted"
    applied? = ins != [] and Enum.all?(ins, fn a -> to_string(a.status) == applied_status end)
    share = case Float.parse(text.(deal_udfd, "assigned_share_pct")) do {v, _} -> v; :error -> 0.0 end
    # A pool decision override saved after the last preview is not in this proposal until the next preview.
    pending =
      Enum.filter(loans, fn a ->
        ov = text.(a.udfd, "pool_override")
        r = text.(a.udfd, "proposed_reason")
        cond do
          ov == "Include" -> not String.starts_with?(r, "included by reviewer")
          ov == "Exclude" -> not String.starts_with?(r, "excluded by reviewer")
          true -> String.starts_with?(r, "included by reviewer") or String.starts_with?(r, "excluded by reviewer")
        end
      end)
    pending_note =
      if code == "" or pending == [], do: [],
      else: [["text", "⚠ Override changed after this proposal: #{pending |> Enum.map(&text.(&1.udfd, "orig_loan_id")) |> Enum.join(", ")}. Run 'DA Pool Decision' with this deal and mode 'Preview #{String.downcase(stage_label)}' again to apply it.", [class: "text-sm text-amber-700 font-semibold pb-2"]]]
    no_proposal = [note.("No proposal yet. Set '3 · Shortlist criteria', then run 'DA Pool Decision' with deal #{deal_code} and mode 'Preview shortlist'. The proposal appears here.")]
    proposal_in_view = fn ->
      if mine == [] do
        no_proposal
      else
        in_pos = pos_sum.(ins)
        cap = case Float.parse(text.(deal_udfd, "sel_max_state_pct")) do {v, _} -> v; :error -> nil end
        target = case Float.parse(text.(deal_udfd, "sel_target_pool_rs")) do {v, _} -> rupees.(v); :error -> "All qualifying loans" end
        states =
          ins |> Enum.group_by(fn a -> text.(a.udfd, "state") end)
          |> Enum.map(fn {st, l} -> {st, pos_sum.(l)} end) |> Enum.sort_by(fn {_, p} -> -p end)
          |> Enum.map(fn {st, p} ->
            pct = if in_pos > 0, do: Float.round(p * 100 / in_pos, 1), else: 0.0
            [(if st == "", do: "-", else: st), rupees.(p), "#{pct}%", (cond do is_nil(cap) -> "-"; pct > cap -> ["badge-error", "Above #{cap}%"]; true -> ["badge-success", "Within #{cap}%"] end)]
          end)
        dd_done = Enum.count(ins, fn a -> text.(a.udfd, "dd_outcome") == "Pass" end)
        cap_text = if is_number(cap), do: "#{cap}%", else: "no limit"
        order_text = case text.(deal_udfd, "sel_order") do "" -> "Lowest current DPD"; o -> o end
        status_line =
          cond do
            applied? -> ["badge-success", "Applied: these loans are #{applied_status}"]
            true -> ["badge-warning", "Waiting for approval: task 'Approve #{String.downcase(stage_label)}', then DA Pool Decision mode 'Apply #{String.downcase(stage_label)}'"]
          end
        kpis = [
          ["Status", status_line],
          ["Loans in", "#{length(ins)} of #{length(loans)} in the latest tape"],
          ["Principal outstanding in", rupees.(in_pos)],
          ["Consideration at the #{share}% bank share", rupees.(in_pos * share / 100)],
          ["Criteria used", "Target #{target}; largest state share #{cap_text}; preference: #{order_text}"]
        ] ++ (if stage_key == "final", do: [["Due diligence", (if dd_done == length(ins), do: ["badge-success", "Completed for every loan (100% by value and count): no retention needed"], else: ["badge-warning", "#{dd_done} of #{length(ins)} loans completed"])]], else: [])
        rows = Enum.map(ins, fn a -> [text.(a.udfd, "orig_loan_id"), to_string(a.primary_borrower || "-"), rupees.(pos_of.(a.udfd)), (case text.(a.udfd, "state") do "" -> "-"; x -> x end), (case text.(a.udfd, "proposed_reason") do "" -> "Meets the criteria"; r -> r end), open_link.(a)] end)
        pending_note ++ [note.("#{stage_label} proposal #{code}. To change it, edit the criteria or a loan's pool decision override, then preview again.")] ++
          [["table", ["#{stage_label} proposal", [["Item", "Value"] | kpis]]],
           ["table", ["Loans in (#{length(ins)})", [["Loan ID", "Borrower", "Principal outstanding", "State", "Why in", ""] | (if rows == [], do: [["No loans", "", "", "", "", ""]], else: rows)]]],
           ["table", ["State mix of the loans in", [["State", "Principal outstanding", "Share", "Limit"] | (if states == [], do: [["-", "-", "-", "-"]], else: states)]]]]
      end
    end
    proposal_out_view = fn ->
      if mine == [] do
        no_proposal
      else
        category = fn a ->
          r = text.(a.udfd, "proposed_reason")
          cond do
            String.starts_with?(r, "over the target") -> {1, "Over the target size", "Yes: raise the target or include it with a reason"}
            String.starts_with?(r, "state cap") or String.starts_with?(r, "district cap") -> {2, "State limit reached", "Yes: raise the state limit or include it with a reason"}
            String.starts_with?(r, "excluded by reviewer") -> {3, "Excluded by the reviewer", "Yes: remove the override on the loan"}
            String.starts_with?(r, "waivable term") -> {4, "Soft rejected (waivable term)", "Yes: pool decision override 'Include' with a reason"}
            String.starts_with?(r, "blocking term") -> {5, "Hard rejected (blocking term)", "No"}
            true -> {6, "Other", "-"}
          end
        end
        clean_reason = fn a ->
          u = a.udfd
          case category.(a) do
            {4, _, _} -> reason_text.(u)
            {5, _, _} -> reason_text.(u)
            _ -> text.(u, "proposed_reason") |> String.replace(" (include with a reason to shortlist)", "")
          end
        end
        rows =
          outs
          |> Enum.sort_by(fn a -> {elem(category.(a), 0), text.(a.udfd, "orig_loan_id")} end)
          |> Enum.map(fn a ->
            {n, label, can} = category.(a)
            [text.(a.udfd, "orig_loan_id"), to_string(a.primary_borrower || "-"), rupees.(pos_of.(a.udfd)), (if n == 5, do: ["badge-error", label], else: ["badge-warning", label]), clean_reason.(a), can, open_link.(a)]
          end)
        pending_note ++ [note.("#{stage_label} proposal #{code}: loans in the latest tape that are not in the proposal, grouped by reason.")] ++ removed_note ++
          [["table", ["Loans out (#{length(outs)})", [["Loan ID", "Borrower", "Principal outstanding", "Why out", "Detail", "Can it be included?", ""] | (if rows == [], do: [["No loans", "", "", "", "", "", ""]], else: rows)]]]]
      end
    end
    changes_view = fn ->
      case change_blocks.() do
        [] -> [note.("No refresh yet: the deal has only its first upload. After a refreshed tape is loaded, every change since the first upload appears here.")]
        blocks -> [note.("What changed between the first upload and the latest tape. Only loans whose result changed are listed one by one.")] ++ blocks
      end
    end

    {title, body} =
      case view do
        "changes" -> {"2 · Changes since first upload", changes_view.()}
        "proposal_in" -> {"4 · Proposal: loans in", proposal_in_view.()}
        "proposal_out" -> {"5 · Proposal: loans out", proposal_out_view.()}
        _ -> {"1 · Pool screening", screening_view.()}
      end
    [["da_pool_" <> view, ["text", title], ["multi", body]]]
  end
end

pool_screening_encoded = pool_view_ast |> Macro.to_string() |> String.replace("__VIEW__", "screening") |> Base.encode64()
pool_changes_encoded = pool_view_ast |> Macro.to_string() |> String.replace("__VIEW__", "changes") |> Base.encode64()
pool_proposal_in_encoded = pool_view_ast |> Macro.to_string() |> String.replace("__VIEW__", "proposal_in") |> Base.encode64()
pool_proposal_out_encoded = pool_view_ast |> Macro.to_string() |> String.replace("__VIEW__", "proposal_out") |> Base.encode64()


stages = [
  ["Application Creation", []],

  ["Pool Intake", [
    [1, "deal_terms_limits**", "Set deal terms and limits", "Enter the cut-off date, the bank's share and the screening limits for this deal; a second person approves. The tape upload stays blocked until this is approved.", "assessment", ["maker:role:da_task_manager", "checker:role:da_task_manager"], [["Deal terms and limits", policy_limits_encoded]], [], "2d"],
    [2, "pool_tape_upload", "Upload pool tape", "In MetaFlows, run 'DA Tape and Documents Intake': pick this deal and upload the pool tape CSV and the loan documents ZIP. In one run every loan is created, screened against the deal terms and given its documents, and the deal moves to Pool Review. Run it again later with a refreshed tape to update every loan.", "data_capture", ["maker:role:da_task_manager"], [], [], "2d"]
  ]],

  ["Pool Review", [
    [1, "pool_decisions**", "Shortlist and final pool", "Use the buttons in order: 1 review the screening, 2 check what changed since the first upload, 3 set the shortlist criteria. Then run 'DA Pool Decision' (this deal, mode 'Preview shortlist') and review 4 and 5. Approve the proposal in its approval task and run mode 'Apply shortlist'. After due diligence, do the same with 'Preview final' and 'Apply final'. Mark this task done when the final pool is applied.", "assessment", ["maker:role:da_task_manager"], [["1 · Pool screening", pool_screening_encoded], ["2 · Changes since first upload", pool_changes_encoded], ["3 · Shortlist criteria", selection_criteria_encoded], ["4 · Proposal: loans in", pool_proposal_in_encoded], ["5 · Proposal: loans out", pool_proposal_out_encoded]], [], "5d"]
  ]],

  ["Final Cut", [
    [1, "da_agreement_executed**", "Executed DA agreement", "Record the executed DA agreement and the originator's accounting basis, and attach the signed agreement.", "documentation", ["maker:role:da_task_manager"], [["Agreement and accounting basis", agreement_encoded]], [], "3d"],
    [2, "consideration_payment**", "Consideration and UTR", "Record the consideration paid to the originator and its UTR; a second person approves. The LMS export cannot be built until this is approved.", "documentation", ["maker:role:da_task_manager", "checker:role:da_task_manager"], [["Payment", payment_encoded]], [], "2d"],
    [3, "lms_export**", "Build LMS export", "Run 'DA Pool Decision' with this deal and mode 'Assign'. The LMS file appears in the deal's Documents; download it for the bank's LMS and mark this task done.", "documentation", ["maker:role:da_task_manager"], [], [], "1d"]
  ]]
]
