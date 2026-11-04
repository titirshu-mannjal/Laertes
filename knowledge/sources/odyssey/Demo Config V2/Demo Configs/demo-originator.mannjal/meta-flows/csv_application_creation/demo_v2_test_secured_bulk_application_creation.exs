# CSV MetaFlow for DemoV2Test-Secured.
# Follows the bulk_case_creation_csv_workflow.exs contract.

inputs = [
  [:form, "application", "Application", [["product_id", "Product ID", "string"]]],
  [:form, "case_csv", "Case CSV", [["files", "Case CSV", "files"]]]
]

application_template = ~S"""
{
  "product_id": "<%= @input.(["application", "product_id"]) %>",
  "lender_unique_id": "<%= @column.("common_application_id") %>",
  "status": "<%= @column.("initial_status") %>",
  "priority": "Medium",
  "primary_borrower": "<%= @column.("applicant_name") %>",
  "primary_borrower_phone_number": "<%= @column.("applicant_mobile") %>",
  "branch_name": "<%= @column.("branch_code") %>",
  "udfd": {
    "batch_id": "<%= @column.("batch_id") %>",
    "source_partner_code": "<%= @column.("source_partner_code") %>",
    "mannjal_application_no": "<%= @column.("mannjal_application_no") %>",
    "application_received_date": "<%= @column_date.("application_received_date") %>",
    "product_type": "<%= @column.("product_type") %>"
  }
}
"""
payload_template = ~S"""
{
  "loan_requirement": {
    "end_use": "<%= @column.("end_use") %>",
    "applied_loan_amount": "<%= @column.("recommended_loan_amount") %>",
    "applied_loan_interest": "<%= @column.("roi_percent") %>",
    "applied_loan_tenure": "<%= @column.("tenure_months") %>",
    "affordable_emi": "<%= @column.("emi_amount") %>"
  },
  "sanction_details": {
    "loan_amount": "<%= @column.("recommended_loan_amount") %>",
    "rate_of_interest": "<%= @column.("roi_percent") %>",
    "tenure": "<%= @column.("tenure_months") %>",
    "installment": "<%= @column.("emi_amount") %>"
  },
  "sole_proprietorships": [
    {
      "name": "<%= @column.("applicant_name") %>",
      "dob": "<%= @column_date.("applicant_dob") %>",
      "gender": "<%= @column.("applicant_gender") %>",
      "marital_status": "<%= @column.("applicant_marital_status") %>",
      "mobile_number": "<%= @column.("applicant_mobile") %>",
      "email": "<%= @column.("applicant_email") %>",
      "applicant_type": "Applicant",
      "profile_segment": "<%= @column.("applicant_occupation") %>",
      "nationality": "Indian",
      "current_address_is_permanent_address": "<%= if @column.("permanent_residence_same_as_current") == "Yes", do: "true", else: "false" %>",
      "udfd": {
        "pan": "<%= @column.("applicant_pan") %>",
        "bureau_score": "<%= @column.("applicant_bureau_score") %>",
        "family_member_count": "<%= @column.("family_member_count") %>",
        "lifestyle_category": "<%= @column.("lifestyle_category") %>"
      },
      "current_address": {
        "address": "<%= @column.("current_residence_address") %>",
        "district": "<%= @column.("current_residence_district") %>",
        "state": "<%= @column.("state") %>",
        "pincode": "<%= @column.("current_residence_pincode") %>",
        "udfd": {
          "owned_by": "<%= @column.("current_residence_owned_by") %>",
          "structure_type": "<%= @column.("current_residence_structure_type") %>",
          "locality_type": "<%= @column.("current_residence_locality_type") %>",
          "stability_months": "<%= @column.("current_residence_stability_months") %>"
        }
      },
      "permanent_address": {
        "address": "<%= @column.("current_residence_address") %>",
        "district": "<%= @column.("current_residence_district") %>",
        "state": "<%= @column.("state") %>",
        "pincode": "<%= @column.("current_residence_pincode") %>"
      },
      "sole_proprietorship_kyc_info": [
        {
          "document_type": "PAN",
          "document_uid": "<%= @column.("applicant_pan") %>",
          "proof_for": "Identity"
        },
        {
          "document_type": "<%= @column.("current_residence_address_proof") %>",
          "document_uid": "<%= @column.("applicant_pan") %>",
          "proof_for": "Address"
        }
      ],
      "sole_proprietorship_credit_info": [
        {
          "credit_bureau": "<%= if @column.("applicant_bureau_score") == "", do: "", else: "Equifax" %>",
          "credit_score": "<%= @column.("applicant_bureau_score") %>",
          "sole_proprietorship_existing_loans": [
            {
              "lender_name": "<%= @column.("existing_loan_1_institution") %>",
              "loan_type": "<%= @column.("existing_loan_1_type") %>",
              "loan_amount": "<%= @column.("existing_loan_1_amount") %>",
              "outstanding_amount": "<%= @column.("existing_loan_1_current_os") %>",
              "monthly_obligations": "<%= @column.("existing_loan_1_emi") %>",
              "loan_status": "<%= @column.("existing_loan_1_dpd_status") %>",
              "obligated_for_foir": "<%= if @column.("existing_loan_1_obligated") == "Yes", do: "true", else: "false" %>"
            }
          ]
        }
      ],
      "sole_proprietorship_business_info": [
        {
          "business_name": "<%= @column.("business_1_name") %>",
          "nature_of_business": "<%= @column.("business_1_industry") %>",
          "years_in_business": "<%= @column.("business_1_vintage_months") %>",
          "date_of_incorporation": "<%= @column_date.("business_1_registration_date") %>",
          "udfd": {
            "role": "<%= @column.("business_1_role") %>",
            "proprietor_name": "<%= @column.("business_1_proprietor_name") %>",
            "udyam_no": "<%= @column.("business_1_udyam_no") %>",
            "vintage_proof": "<%= @column.("business_1_vintage_proof") %>",
            "avg_monthly_revenue": "<%= @column.("business_1_avg_monthly_revenue") %>",
            "total_expenses": "<%= @column.("business_1_total_expenses") %>",
            "income_for_foir": "<%= @column.("business_1_income_for_foir") %>"
          },
          "sole_proprietorship_office_address": [
            {
              "address": "<%= @column.("business_address") %>",
              "district": "<%= @column.("business_address_district") %>",
              "state": "<%= @column.("state") %>",
              "pincode": "<%= @column.("business_address_pincode") %>",
              "udfd": {
                "owned_by": "<%= @column.("business_address_owned_by") %>",
                "stability_months": "<%= @column.("business_address_stability_months") %>"
              }
            }
          ]
        }
      ],
      "sole_proprietorship_financial_info": {
        "sole_proprietorship_bank_accounts": [
          {
            "bank_name": "<%= @column.("primary_bank_name") %>",
            "account_number": "<%= @column.("primary_bank_account_no") %>",
            "account_holder_name": "<%= @column.("primary_bank_account_holder") %>",
            "account_type": "<%= @column.("primary_bank_account_type") %>",
            "account_age": "<%= @column.("primary_bank_vintage_months") %>",
            "sole_proprietorship_banking_analysis": [
              {
                "statement_from": "<%= @column_date.("primary_bank_statement_from") %>",
                "statement_to": "<%= @column_date.("primary_bank_statement_to") %>",
                "average_bank_balance": "<%= @column.("primary_bank_abb") %>",
                "last_transaction_date": "<%= @column_date.("primary_bank_last_txn_date") %>"
              }
            ]
          }
        ],
        "sole_proprietorship_other_income_and_expenses": [
          {
            "income_source": "Business",
            "average_gross_receipts_per_month": "<%= @column.("business_1_avg_monthly_revenue") %>",
            "net_monthly_income": "<%= @column.("business_1_net_monthly_income") %>",
            "net_profit_margin": "<%= @column.("business_1_net_margin_percent") %>",
            "udfd": {
              "total_business_expenses": "<%= @column.("business_1_total_expenses") %>",
              "industry_margin_percent": "<%= @column.("business_1_industry_margin_percent") %>"
            }
          }
        ]
      }
    }
  ]
}
"""

csv_config = %{
  csv_path: ["case_csv", "files"],
  required_columns: [
    "common_application_id",
    "initial_status",
    "branch_code",
    "applicant_name",
    "applicant_mobile",
    "recommended_loan_amount",
    "roi_percent",
    "tenure_months"
  ],
  application_template: application_template,
  payload_template: payload_template
}

dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, workflow_state, _application ->
      csv_config = unquote(Macro.escape(csv_config))
      inspect_result = get_in(workflow_state || %{}, ["steps", "inspect_csv", "result"]) || %{}
      rows = Map.get(inspect_result, "rows", [])
      product_id = get_in(workflow_inputs || %{}, ["application", "product_id"])

      text = fn
        nil -> "n/a"
        value when is_binary(value) -> value
        value -> to_string(value)
      end

      short_id = fn
        value when is_binary(value) -> String.slice(value, 0, 8)
        value -> text.(value)
      end

      application_link = fn
        value when is_binary(value) and value != "" ->
          if is_binary(product_id) and product_id != "" do
            ["button_link", short_id.(value), "/products/#{product_id}/applications/#{value}"]
          else
            short_id.(value)
          end

        _value ->
          "n/a"
      end

      duration = fn
        %{"duration_ms" => ms} when is_integer(ms) and ms >= 0 ->
          if ms < 1_000, do: "#{ms}ms", else: "#{Float.round(ms / 1_000, 1)}s"

        _result ->
          "n/a"
      end

      list = fn title, rows -> ["list", [title, rows]] end

      error_message = fn result ->
        Map.get(result, "error") ||
          Map.get(result, "reason") ||
          Map.get(result, "bad_result") ||
          "n/a"
      end

      normalize_result = fn
        result when is_map(result) -> result
        reason -> %{"status" => "failed", "error" => inspect(reason)}
      end

      csv_inspect_render = fn result ->
        list.("Case CSV Inspection", [
          ["CSV", get_in(result, ["csv", "filename"]) || "n/a"],
          ["Rows", Map.get(result, "row_count", 0)],
          ["Columns", length(Map.get(result, "headers", []))],
          ["Workspace", Map.get(result, "workspace") || "n/a"]
        ])
      end

      case_row_render = fn result ->
        status = Map.get(result, "status") || "completed"

        rows = [
          ["Row", Map.get(result, "row_number") || "n/a"],
          ["Status", status],
          ["Application", application_link.(Map.get(result, "application_id"))],
          ["Lender ID", Map.get(result, "lender_unique_id") || "n/a"],
          ["Borrower", Map.get(result, "primary_borrower") || "n/a"],
          ["Duration", duration.(result)]
        ]

        rows =
          if status == "failed" do
            rows ++ [["Error", error_message.(result)]]
          else
            rows
          end

        list.("Case Creation", rows)
      end

      case_summary_render = fn summary ->
        list.("Bulk Case Summary", [
          ["Rows", Map.get(summary, "total", 0)],
          ["Succeeded", Map.get(summary, "succeeded", 0)],
          ["Failed", Map.get(summary, "failed", 0)],
          ["CSV", get_in(summary, ["csv", "filename"]) || "n/a"]
        ])
      end

      with_render = fn result, render ->
        result
        |> normalize_result.()
        |> Map.put("render_component", render)
      end

      row_steps =
        rows
        |> Enum.with_index(1)
        |> Enum.map(fn {row_entry, index} ->
          [
            "create_case_#{index}",
            "Create Case #{index}",
            [["inspect_csv"]],
            fn wi, _step_results, _message, _ctx ->
              case Dash.MetaFlows.Extensions.CSVExtractor.create_case(row_entry, wi, csv_config) do
                {:ok, result} ->
                  {:ok, with_render.(result, case_row_render.(result))}

                {:error, result} ->
                  result = normalize_result.(result)
                  {:error, with_render.(result, case_row_render.(result))}
              end
            end
          ]
        end)

      row_step_ids = Enum.map(row_steps, fn [step_id | _rest] -> step_id end)
      summary_dependencies = if row_step_ids == [], do: ["inspect_csv"], else: row_step_ids

      [
        [
          [
            "inspect_csv",
            "Inspect Case CSV",
            [[]],
            fn wi, _step_results, _message, ctx ->
              case Dash.MetaFlows.Extensions.CSVExtractor.inspect_csv(wi, csv_config, %{
                     run_id: ctx.run_id
                   }) do
                {:ok, result} ->
                  {:ok, with_render.(result, csv_inspect_render.(result))}

                {:error, reason} ->
                  result = normalize_result.(reason)
                  {:failed, with_render.(result, csv_inspect_render.(result))}
              end
            end
          ]
        ] ++
          row_steps ++
          [
            [
              "summarize_bulk_cases",
              "Summarize Bulk Cases",
              [summary_dependencies],
              fn _wi, step_results, _message, _ctx ->
                inspect_result = Map.get(step_results, "inspect_csv", %{})

                results =
                  step_results
                  |> Enum.filter(fn {step_id, _result} ->
                    String.starts_with?(step_id, "create_case_")
                  end)
                  |> Enum.map(fn {_step_id, result} -> result end)

                summary =
                  Dash.MetaFlows.Extensions.CSVExtractor.summarize_cases(
                    inspect_result,
                    results
                  )

                Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(inspect_result)

                summary = Map.put(summary, "render_component", case_summary_render.(summary))

                Dash.MetaFlows.Extensions.StepSummary.terminal_result(summary)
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
