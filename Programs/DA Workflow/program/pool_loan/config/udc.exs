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
          title: "Due diligence",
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
              inner_id: "da_dd-" <> to_string(application_id || :new),
              layout_key: "da_dd",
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
        "da_dd",
        ["text", "Due diligence"],
        [
          "multi",
          [
            ["text", "DD reviewer records the due-diligence outcome and remarks for this loan.", [class: "text-xs text-gray-500 pb-2"]],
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
    %{"name" => "dd_remarks", "type" => "textarea", "label" => "DD remarks"}
  ]
}

application_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Eligible", "Not eligible", "Data missing", "Shortlisted", "Selected", "Not selected", "Assigned"]]]
    x -> x
  end)

application_listing_udl = DashWeb.ProductApplicationLive.Utils.default_layout()
|> Enum.map( fn
  ["status", l, _] -> ["status", l, ["options", ["Eligible", "Not eligible", "Data missing", "Shortlisted", "Selected", "Not selected", "Assigned"]]]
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


# Stages follow DA Program Map.html: Screening, Due Diligence (task L-T1), Approved for Purchase.
stages = [
  ["Screening", []],
  ["Due Diligence", [
    [1, "dd_checklist", "DD checklist and outcome", "DD reviewer completes the due-diligence checklist and records the outcome.", "verification", ["maker:role:da_dd_reviewer"], [["Due diligence", dd_encoded]], [], "3d"]
  ]],
  ["Approved for Purchase", []]
]
