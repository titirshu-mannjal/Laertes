# EPL bulk application creation from one CAM case-pack ZIP.
#
# Expected package:
#   Application Data/
#     <lender_unique_id>_<business name>/
#       cam.xlsx
#       applicant/kyc_info/...
#       applicant/business_info/...
#       applicant/credit_info/...
#       applicant/financial_info/...
#       applicant/verification_details/...
#
# The CAM workbook is extracted with the same Dash Extractor extension used by
# bulk_cam_case_pack_workflow.exs. Applications are created only after the user
# approves the prepared batch.

product_id = "07ec2ecf-5e58-4191-be83-867f43ac9838"

inputs = [
  [
    :form,
    "cam_batch",
    "EPL CAM application batch",
    [["files", "Application Data ZIP", "files"]]
  ]
]

roles = [
  ["viewer", ["view"]],
  ["operator", ["view", "create", "pause", "resume", "cancel", "retry"]]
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
           get_in(state, ["steps", "cleanup_workspace", "result"]) ||
             get_in(state, ["steps", "create_batch", "result"])}
        else
          {:pending, %{"status" => run["status"]}}
        end
      end
    end
  ]
]

# EPL CAMs exist in two column layouts. Newer files use C/F; three legacy files
# use B/E. Empty C/F cells therefore fall back to B/E.
cam_template = ~S"""
<%
  sales_value_column = if @cell.("CAM:E24") == "GST Data Available", do: "F", else: "E"
  sales_cell = fn row ->
    @cell.("CAM:" <> sales_value_column <> Integer.to_string(row))
  end
  number = fn value ->
    case Float.parse(to_string(value || "")) do
      {parsed, _rest} -> parsed
      _ -> nil
    end
  end
  policy_score = fn value, first_row ->
    parsed_value = number.(value)
    matching_rows =
      Enum.filter(first_row..(first_row + 4), fn row ->
        lower = number.(@cell.("Policy:K" <> Integer.to_string(row)))
        upper_raw = @cell.("Policy:J" <> Integer.to_string(row))
        upper =
          if is_binary(upper_raw) and String.starts_with?(upper_raw, "=") do
            previous_lower = number.(@cell.("Policy:K" <> Integer.to_string(row - 1)))
            if row == 12, do: 1_000_000_000, else: previous_lower - 0.00001
          else
            number.(upper_raw)
          end
        parsed_value != nil and lower != nil and upper != nil and lower <= parsed_value and parsed_value <= upper
      end)
    case List.last(matching_rows) do
      nil -> nil
      row -> @cell.("Policy:L" <> Integer.to_string(row))
    end
  end
  raw_sales_score = sales_cell.(34)
  gst_sales_bands? =
    to_string(sales_cell.(24) || "") |> String.downcase() == "false" and
      to_string(sales_cell.(25) || "") |> String.downcase() == "true"
  sales_score =
    if raw_sales_score not in [nil, ""] and not String.starts_with?(to_string(raw_sales_score), "=") do
      raw_sales_score
    else
      average_sales_score = policy_score.(sales_cell.(27), if(gst_sales_bands?, do: 26, else: 5))
      q2_q1_score = policy_score.(sales_cell.(28), 12)
      transacting_months_score = policy_score.(sales_cell.(29), 19)
      scores = [average_sales_score, q2_q1_score, transacting_months_score] |> Enum.reject(&is_nil/1)
      if length(scores) == 3, do: Enum.min(scores), else: ""
    end
  raw_sales_multiplier = sales_cell.(35)
  sales_multiplier =
    if raw_sales_multiplier not in [nil, ""] and not String.starts_with?(to_string(raw_sales_multiplier), "=") do
      raw_sales_multiplier
    else
      score_row =
        Enum.find(5..9, fn row ->
          number.(@cell.("Policy:N" <> Integer.to_string(row))) == number.(sales_score)
        end)
      if score_row, do: @cell.("Policy:Q" <> Integer.to_string(score_row)), else: ""
    end
%>
{
  "application": {
    "product_id": "<%= @product_id %>",
    "status": "Live",
    "priority": "High",
    "lender_unique_id": "<%= @case_id |> String.split("_", parts: 2) |> List.first() %>",
    "primary_borrower": "<%= case String.split(@case_id, "_", parts: 2) do [_id, name] -> name; _ -> @case_id end %>",
    "primary_borrower_phone_number": "<%= if @cell.("CAM:C8") in [nil, ""], do: @cell.("CAM:B8"), else: @cell.("CAM:C8") %>"
    ,"branch_name": ""
    ,"udfd": {
      "RM Employee Name": "Aditya Vilas Dhurjad/ SAM1823",
      "DRM": "Kashyap Venkatramani /SAM0780",
      "Credit Group": "",
      "Vertical": "",
      "Program": "",
      "Constitution": "",
      "LOT Number": "",
      "Status Remarks": ""
    }
  },
  "payload": {
    "loan_requirement": {
      "applied_loan_amount": "<%= if @cell.("CAM:F52") in [nil, ""], do: @cell.("CAM:E52"), else: @cell.("CAM:F52") %>",
      "applied_loan_tenure": <%= tenure = if @cell.("CAM:F54") in [nil, ""], do: @cell.("CAM:E54"), else: @cell.("CAM:F54"); case Regex.run(~r/\d+/, to_string(tenure || "")) do [value] -> value; _ -> "null" end %>,
      "udfd": {}
    },
    "sole_proprietorships": [
      {
        "name": "<%= if @cell.("CAM:C6") in [nil, ""], do: @cell.("CAM:B6"), else: @cell.("CAM:C6") %>",
        "email": "<%= if @cell.("CAM:C9") in [nil, ""], do: @cell.("CAM:B9"), else: @cell.("CAM:C9") %>",
        "mobile_number": "<%= if @cell.("CAM:C8") in [nil, ""], do: @cell.("CAM:B8"), else: @cell.("CAM:C8") %>",
        "dob": "<%= if @cell.("CAM:C10") in [nil, ""], do: @cell_date.("CAM:B10"), else: @cell_date.("CAM:C10") %>",
        "gender": "<%= if @cell.("CAM:C11") in [nil, ""], do: @cell.("CAM:B11"), else: @cell.("CAM:C11") %>",
        "marital_status": "",
        "applicant_type": "Applicant",
        "relationship_with_applicant": "Self",
        "current_address_is_permanent_address": true,
        "udfd": {
          "Occupation*": "Self Employed"
        },
        "current_address": {
          "address": "<%= address = if @cell.("CAM:C16") in [nil, ""], do: @cell.("CAM:B16"), else: @cell.("CAM:C16"); String.replace(to_string(address || ""), ~r/[\r\n]+/, " ") %>",
          "landmark": "<%= if @cell.("CAM:C17") in [nil, ""], do: @cell.("CAM:B17"), else: @cell.("CAM:C17") %>",
          "city": "<%= if @cell.("CAM:C18") in [nil, ""], do: @cell.("CAM:B18"), else: @cell.("CAM:C18") %>",
          "district": "<%= if @cell.("CAM:C18") in [nil, ""], do: @cell.("CAM:B18"), else: @cell.("CAM:C18") %>",
          "state": "<%= if @cell.("CAM:C20") in [nil, ""], do: @cell.("CAM:B20"), else: @cell.("CAM:C20") %>",
          "pincode": "<%= if @cell.("CAM:C19") in [nil, ""], do: @cell.("CAM:B19"), else: @cell.("CAM:C19") %>"
        },
        "permanent_address": {
          "address": "<%= address = if @cell.("CAM:C16") in [nil, ""], do: @cell.("CAM:B16"), else: @cell.("CAM:C16"); String.replace(to_string(address || ""), ~r/[\r\n]+/, " ") %>",
          "landmark": "<%= if @cell.("CAM:C17") in [nil, ""], do: @cell.("CAM:B17"), else: @cell.("CAM:C17") %>",
          "city": "<%= if @cell.("CAM:C18") in [nil, ""], do: @cell.("CAM:B18"), else: @cell.("CAM:C18") %>",
          "district": "<%= if @cell.("CAM:C18") in [nil, ""], do: @cell.("CAM:B18"), else: @cell.("CAM:C18") %>",
          "state": "<%= if @cell.("CAM:C20") in [nil, ""], do: @cell.("CAM:B20"), else: @cell.("CAM:C20") %>",
          "pincode": "<%= if @cell.("CAM:C19") in [nil, ""], do: @cell.("CAM:B19"), else: @cell.("CAM:C19") %>"
        },
        "sole_proprietorship_business_info": [
          {
            "business_name": "<%= if @cell.("CAM:F6") in [nil, ""], do: @cell.("CAM:E6"), else: @cell.("CAM:F6") %>",
            "attachments": __BUSINESS_ATTACHMENTS__,
            "nature_of_business": "retail and trade grocerry store",
            "date_of_incorporation": "<%= if @cell.("CAM:F8") in [nil, ""], do: @cell_date.("CAM:E8"), else: @cell_date.("CAM:F8") %>",
            "years_in_business": "<%= if @cell.("CAM:F9") in [nil, ""], do: @cell.("CAM:E9"), else: @cell.("CAM:F9") %>",
            "office_type": "Owned",
            "sole_proprietorship_office_address": [
              {
                "address": "<%= address = if @cell.("CAM:F7") in [nil, ""], do: @cell.("CAM:E7"), else: @cell.("CAM:F7"); String.replace(to_string(address || ""), ~r/[\r\n]+/, " ") %>",
                "city": "<%= if @cell.("CAM:F11") in [nil, ""], do: @cell.("CAM:E11"), else: @cell.("CAM:F11") %>",
                "district": "<%= if @cell.("CAM:F11") in [nil, ""], do: @cell.("CAM:E11"), else: @cell.("CAM:F11") %>",
                "state": "<%= if @cell.("CAM:F10") in [nil, ""], do: @cell.("CAM:E10"), else: @cell.("CAM:F10") %>",
                "pincode": "<%= if @cell.("CAM:F12") in [nil, ""], do: @cell.("CAM:E12"), else: @cell.("CAM:F12") %>",
                "udfd": {}
              }
            ],
            "udfd": {
              "Locality Type*": "Urban - commercial",
              "Type of Structure*": "Shop in complex / Apartment"
            }
          }
        ],
        "sole_proprietorship_financial_info": {
          "udfd": {
            "Average Monthly Credits": "<%= if @cell.("CAM:C26") in [nil, ""], do: @cell.("CAM:B26"), else: @cell.("CAM:C26") %>",
            "Average Bank Balance": "<%= if @cell.("CAM:C29") in [nil, ""], do: @cell.("CAM:B29"), else: @cell.("CAM:C29") %>"
          },
          "sole_proprietorship_bank_accounts": [
            {
              "attachments": __BANK_ATTACHMENTS__,
              "account_number": "<%= if @cell.("CAM:F16") in [nil, ""], do: @cell.("CAM:E16"), else: @cell.("CAM:F16") %>",
              "account_holder_name": "<%= if @cell.("CAM:F17") in [nil, ""], do: @cell.("CAM:E17"), else: @cell.("CAM:F17") %>",
              "ifsc_code": "<%= if @cell.("CAM:F18") in [nil, ""], do: @cell.("CAM:E18"), else: @cell.("CAM:F18") %>",
              "account_type": "<%= if @cell.("CAM:F19") in [nil, ""], do: @cell.("CAM:E19"), else: @cell.("CAM:F19") %>",
              "udfd": {}
            }
          ],
          "sole_proprietorship_gst": {
            "udfd": {},
            "sole_proprietorship_gst_returns": [
              {
                "scheme": "",
                "gstin": "",
                "gst_return": "",
                "return_period_from": "",
                "return_period_to": "",
                "return_filing_date": "",
                "udfd": {
                  "Sales Score": "<%= sales_score %>",
                  "Sales multiplier": "<%= sales_multiplier %>"
                },
                "sole_proprietorship_gst_analysis": {
                  "udfd": {},
                  "turnover": "<%= sales_cell.(26) %>"
                }
              }
            ]
          },
          "sole_proprietorship_itr_and_financials": __ITR_ROWS__
        },
        "sole_proprietorship_credit_info": [
          {
            "attachments": __CIBIL_ATTACHMENTS__,
            "credit_bureau": "<%= if @cell.("CAM:C39") in [nil, ""], do: @cell.("CAM:B39"), else: @cell.("CAM:C39") %>",
            "credit_score": "<%= if @cell.("CAM:C38") in [nil, ""], do: @cell.("CAM:B38"), else: @cell.("CAM:C38") %>",
            "udfd": {
              "Highest Sanction Limit": "<%= if @cell.("CAM:C40") in [nil, ""], do: @cell.("CAM:B40"), else: @cell.("CAM:C40") %>",
              "Bureau Score": "<%= value = if @cell.("CAM:C47") in [nil, ""], do: @cell.("CAM:B47"), else: @cell.("CAM:C47"); if String.starts_with?(to_string(value || ""), "="), do: Enum.min(Enum.map(41..46, fn row -> score = if @cell.("CAM:C" <> Integer.to_string(row)) in [nil, ""], do: @cell.("CAM:B" <> Integer.to_string(row)), else: @cell.("CAM:C" <> Integer.to_string(row)); score end)), else: value %>",
              "Highest Sanctioned Limit Multiplier": "<%= multiplier = if @cell.("CAM:C48") in [nil, ""], do: @cell.("CAM:B48"), else: @cell.("CAM:C48"); if String.starts_with?(to_string(multiplier || ""), "="), do: (bureau_score = if @cell.("CAM:C47") in [nil, ""], do: @cell.("CAM:B47"), else: @cell.("CAM:C47"); score = if String.starts_with?(to_string(bureau_score || ""), "="), do: Enum.min(Enum.map(41..46, fn row -> value = if @cell.("CAM:C" <> Integer.to_string(row)) in [nil, ""], do: @cell.("CAM:B" <> Integer.to_string(row)), else: @cell.("CAM:C" <> Integer.to_string(row)); value end)), else: bureau_score; case to_string(score) do "4" -> @cell.("Policy:O5"); "3" -> @cell.("Policy:O6"); "2" -> @cell.("Policy:O7"); "1" -> @cell.("Policy:O8"); "0" -> @cell.("Policy:O9"); _ -> "" end), else: multiplier %>"
            },
            "sole_proprietorship_existing_loans": []
          }
        ],
        "sole_proprietorship_kyc_info": [
          {
            "document_type": "PAN",
            "document_uid": "<%= if @cell.("CAM:C7") in [nil, ""], do: @cell.("CAM:B7"), else: @cell.("CAM:C7") %>",
            "attachments": __PAN_ATTACHMENTS__,
            "udfd": {}
          }__KYC_EXTRA_ROWS__
        ],
        "sole_proprietorship_verification_details": []
      }
    ]
  }
}
"""

approval_form_ast =
  quote do
    fn _inputs, step_results, current_user, saved_item, ctx ->
      workflow_run = Dash.MetaFlows.WorkflowStorage.get_workflow_run(ctx.run_id)
      run = Dash.MetaFlows.get_meta_flow_run!(workflow_run.meta_flow_run_id)
      allowed? = Dash.MetaFlows.user_can_meta_flow?(current_user, run.meta_flow_id, :create)
      inspected = Map.fetch!(step_results, "inspect_zip")
      cam_count =
        inspected
        |> Map.get("files", [])
        |> Enum.count(fn file ->
          String.downcase(Path.basename(file["filename"] || "")) == "cam.xlsx"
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
            Enum.map([{"Approve batch", "Approve"}, {"Reject batch", "Reject"}], fn {label, decision} ->
              [
                "live_component",
                %{
                  module: DashWeb.Components.ActionButtonComponent,
                  id: "epl-cam-approval-#{ctx.run_id}-#{decision}",
                  label: label,
                  data: %{"decision" => decision},
                  fun: fn data, _application, _user -> {:saved, data} end
                }
              ]
            end)
          else
            [["text", "A user with create permission must review this batch."]]
          end

        {:waiting,
         [
           "layout",
           "Review EPL CAM batch",
           [
             "multi",
             [
               ["list", ["Batch summary", [["CAM workbooks", cam_count], ["Product", "EPL"]]]],
               ["text", "Approve starts CAM extraction and creates the applications. Reject creates nothing."]
             ] ++ actions
           ]
         ]}
      end
    end
  end

approval_form_encoded = approval_form_ast |> :erlang.term_to_binary() |> Base.encode64()

dag_executor_config_fn_ast =
  quote do
    fn _workflow_inputs, workflow_state, _application ->
      product_id = unquote(product_id)
      template = unquote(cam_template)

      normalize_result = fn
        result when is_map(result) -> result
        reason -> %{"status" => "failed", "error" => inspect(reason)}
      end

      list = fn title, rows -> ["list", [title, rows]] end

      number_from = fn
        value when is_integer(value) -> value * 1.0
        value when is_float(value) -> value
        value when is_binary(value) ->
          cleaned = value |> String.replace(",", "") |> String.trim()

          case Regex.run(~r/-?\d+(?:\.\d+)?/, cleaned) do
            [number] ->
              case Float.parse(number) do
                {parsed, ""} -> parsed
                _ -> nil
              end

            _ ->
              nil
          end

        _ ->
          nil
      end

      normalize_extracted_data = fn data ->
        update_in(data, ["payload", "loan_requirement"], fn loan_requirement ->
          loan_requirement = loan_requirement || %{}
          amount = number_from.(loan_requirement["applied_loan_amount"])
          tenure = number_from.(loan_requirement["applied_loan_tenure"])

          loan_requirement
          |> then(fn value ->
            if is_number(amount) do
              Map.put(value, "applied_loan_amount", %{
                "amount" => round(amount * 100),
                "currency" => "INR"
              })
            else
              Map.delete(value, "applied_loan_amount")
            end
          end)
          |> then(fn value ->
            if is_number(tenure) do
              Map.put(value, "applied_loan_tenure", trunc(tenure))
            else
              Map.delete(value, "applied_loan_tenure")
            end
          end)
        end)
      end

      result_render = fn result ->
        list.("EPL application creation", [
          ["Cases", result["total"] || 0],
          ["Created", result["succeeded"] || 0],
          ["Failed", result["failed"] || 0],
          ["Decision", result["decision"] || "n/a"]
        ])
      end

      create_application = fn attrs ->
        product = Dash.Products.get_product_details!(attrs["product_id"])

        with {:ok, first_stage_name} <- Dash.Applications.Stages.first(product.application_requirements) do
          completed_stage = String.trim(first_stage_name)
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

          attrs =
            attrs
            |> Map.put("completed_stage", completed_stage)
            |> Map.put("stages_meta", %{completed_stage => stage_meta})

          Dash.NetworkUtils.update_version(
            fn current_product ->
              changeset =
                Dash.Applications.change_application(
                  %Dash.Applications.Application{product_id: current_product.id},
                  attrs
                )

              Dash.Applications.create_application(current_product, changeset, %{
                skip: true,
                event_name: "application_created",
                log_values: %{user_name: "MetaFlow", user_role_name: "Automation"}
              })
            end,
            attrs["product_id"],
            :application_only
          )
          |> case do
            {:ok, {:ok, %Dash.Applications.Application{} = application}} -> {:ok, application}
            {:ok, %Dash.Applications.Application{} = application} -> {:ok, application}
            %Dash.Applications.Application{} = application -> {:ok, application}
            {:error, reason} -> {:error, reason}
            other -> {:error, other}
          end
        end
      end

      insert_payload = fn application, payload ->
        Dash.OpenAICaller.mark_application_as_gpt_extraction_started(application)
        Dash.NetworkUtils.update_version(application.id)
        current = Dash.Applications.get_application!(application.id)
        Dash.OpenAICaller.insert_juice_to_db(payload, application.id)
        Dash.Extractor.Attachments.register(current, payload)
        Dash.OpenAICaller.mark_application_as_gpt_extracted(current)
        :ok
      end

      upload_files = fn files ->
        Enum.reduce_while(files, {:ok, %{}}, fn file, {:ok, uploaded} ->
          case Dash.MetaFlows.MaterializedFileUploader.upload(%{
                 "path" => file["path"],
                 "name" => Path.basename(file["filename"] || "document")
               }) do
            {:ok, attachment} ->
              key = attachment["s3_path"] || attachment[:s3_path] || file["filename"]
              {:cont, {:ok, Map.put(uploaded, key, attachment)}}

            {:error, reason} ->
              {:halt, {:error, reason}}
          end
        end)
      end

      route_files = fn files ->
        Enum.group_by(files, fn file ->
          path = String.downcase(file["filename"] || "")

          cond do
            String.contains?(path, "/kyc_info/pan/") -> :pan
            String.contains?(path, "/kyc_info/aadhar/") -> :aadhar
            String.contains?(path, "/kyc_info/photos/") -> :photo
            String.contains?(path, "/kyc_info/udyam/") -> :udyam
            String.contains?(path, "/kyc_info/fssai/") -> :fssai
            String.contains?(path, "/kyc_info/shop_establishment/") -> :shop_establishment
            String.contains?(path, "/kyc_info/gst/") -> :gst
            String.contains?(path, "/kyc_info/cpv/") -> :cpv
            String.contains?(path, "shop_photo") or String.contains?(path, "shop photo") -> :shop_photos
            String.contains?(path, "/credit_info/cibil/") -> :cibil
            String.contains?(path, "/business_info/") -> :business_photo
            String.contains?(path, "/financial_info/bank_accounts/") -> :bank
            String.contains?(path, "/financial_info/itr_and_financials/") -> :itr
            String.contains?(path, "/verification_details/residence/") -> :residence
            true -> :other
          end
        end)
      end

      add_attachments = fn payload, files ->
        routed = files |> route_files.() |> Map.delete(:other)

        uploaded =
          Enum.reduce_while(routed, {:ok, %{}}, fn {category, category_files}, {:ok, acc} ->
            case upload_files.(category_files) do
              {:ok, attachments} -> {:cont, {:ok, Map.put(acc, category, attachments)}}
              {:error, reason} -> {:halt, {:error, reason}}
            end
          end)

        case uploaded do
          {:error, reason} ->
            {:error, reason}

          {:ok, attachments_by_category} ->
            [sole_prop | remaining] = payload["sole_proprietorships"]

            doc_types = [
              {:pan, "PAN"},
              {:aadhar, "Aadhar"},
              {:photo, "Photo"},
              {:udyam, "Udhyam"},
              {:gst, "GST"},
              {:fssai, "FSSAI"},
              {:shop_establishment, "Shops and Establishment"},
              {:shop_photos, "Shop Photos"},
              {:cpv, "CPV"},
              {:residence, "Rental agreement / Lease deed"}
            ]

            kyc_rows =
              Enum.flat_map(doc_types, fn {category, document_type} ->
                case Map.get(attachments_by_category, category, %{}) do
                  attachments when map_size(attachments) > 0 ->
                    existing =
                      sole_prop
                      |> Map.get("sole_proprietorship_kyc_info", [])
                      |> Enum.find(&(&1["document_type"] == document_type))

                    [
                      (existing || %{"document_type" => document_type, "udfd" => %{}})
                      |> Map.put("attachments", attachments)
                    ]

                  _ ->
                    []
                end
              end)

            business_rows = Map.get(sole_prop, "sole_proprietorship_business_info", [])
            financial = Map.get(sole_prop, "sole_proprietorship_financial_info", %{})
            credit_rows = Map.get(sole_prop, "sole_proprietorship_credit_info", [])

            business_rows =
              case Map.get(attachments_by_category, :business_photo, %{}) do
                attachments when map_size(attachments) > 0 ->
                  Enum.map(business_rows, &Map.put(&1, "attachments", attachments))

                _ ->
                  business_rows
              end

            bank_attachments = Map.get(attachments_by_category, :bank, %{})
            bank_rows =
              financial
              |> Map.get("sole_proprietorship_bank_accounts", [])
              |> Enum.map(fn row ->
                if map_size(bank_attachments) > 0, do: Map.put(row, "attachments", bank_attachments), else: row
              end)

            financial = Map.put(financial, "sole_proprietorship_bank_accounts", bank_rows)

            financial =
              case Map.get(attachments_by_category, :itr, %{}) do
                attachments when map_size(attachments) > 0 ->
                  Map.put(financial, "sole_proprietorship_itr_and_financials", [
                    %{"finance_type" => "CAM supporting financials", "attachments" => attachments, "udfd" => %{}}
                  ])

                _ ->
                  financial
              end

            cibil_attachments = Map.get(attachments_by_category, :cibil, %{})
            credit_rows =
              Enum.map(credit_rows, fn row ->
                if map_size(cibil_attachments) > 0, do: Map.put(row, "attachments", cibil_attachments), else: row
              end)

            sole_prop =
              sole_prop
              |> Map.put("sole_proprietorship_kyc_info", kyc_rows)
              |> Map.put("sole_proprietorship_business_info", business_rows)
              |> Map.put("sole_proprietorship_financial_info", financial)
              |> Map.put("sole_proprietorship_credit_info", credit_rows)

            {:ok, Map.put(payload, "sole_proprietorships", [sole_prop | remaining])}
        end
      end

      inspect_result =
        get_in(workflow_state || %{}, ["steps", "inspect_zip", "result"]) || %{}

      cam_files =
        inspect_result
        |> Map.get("files", [])
        |> Enum.filter(fn file -> String.downcase(Path.basename(file["filename"] || "")) == "cam.xlsx" end)
        |> Enum.sort_by(&Map.get(&1, "filename", ""))

      cam_extract_render = fn result ->
        status = Map.get(result, "status") || "completed"
        rows = [["File", Map.get(result, "filename") || "n/a"], ["Status", status]]
        rows = if status == "failed", do: rows ++ [["Error", Map.get(result, "error") || "n/a"]], else: rows
        list.("EPL CAM extraction", rows)
      end

      with_render = fn result ->
        normalized = normalize_result.(result)
        Map.put(normalized, "render_component", cam_extract_render.(normalized))
      end

      build_case_template = fn file_entry ->
        cam_path = file_entry["path"]

        if is_binary(cam_path) and File.regular?(cam_path) do
          case_dir = Path.dirname(cam_path)

          case_files =
            Path.join(case_dir, "applicant/**/*")
            |> Path.wildcard()
            |> Enum.filter(&File.regular?/1)
            |> Enum.reject(&(Path.basename(&1) == ".DS_Store"))
            |> Enum.map(fn path ->
              %{"path" => path, "filename" => Path.relative_to(path, case_dir)}
            end)

          uploaded =
            case_files
            |> route_files.()
            |> Map.delete(:other)
            |> Enum.reduce_while({:ok, %{}}, fn {category, files}, {:ok, acc} ->
              case upload_files.(files) do
                {:ok, attachments} -> {:cont, {:ok, Map.put(acc, category, attachments)}}
                {:error, reason} -> {:halt, {:error, reason}}
              end
            end)

          case uploaded do
            {:ok, attachments} ->
              get_attachments = fn category -> Map.get(attachments, category, %{}) end

              kyc_extra_rows =
                [
                  {:aadhar, "Aadhar"},
                  {:photo, "Photo"},
                  {:udyam, "Udhyam"},
                  {:gst, "GST"},
                  {:fssai, "FSSAI"},
                  {:shop_establishment, "Shops and Establishment"},
                  {:shop_photos, "Shop Photos"},
                  {:cpv, "CPV"},
                  {:residence, "Rental agreement / Lease deed"}
                ]
                |> Enum.flat_map(fn {category, document_type} ->
                  attachment_map = get_attachments.(category)

                  if map_size(attachment_map) > 0 do
                    [
                      JSON.encode!(%{
                        "document_type" => document_type,
                        "attachments" => attachment_map,
                        "udfd" => %{}
                      })
                    ]
                  else
                    []
                  end
                end)

              itr_rows =
                case get_attachments.(:itr) do
                  itr when map_size(itr) > 0 ->
                    [%{"finance_type" => "CAM supporting financials", "attachments" => itr, "udfd" => %{}}]

                  _ ->
                    []
                end

              replacements = [
                {"__BUSINESS_ATTACHMENTS__", JSON.encode!(get_attachments.(:business_photo))},
                {"__BANK_ATTACHMENTS__", JSON.encode!(get_attachments.(:bank))},
                {"__ITR_ROWS__", JSON.encode!(itr_rows)},
                {"__CIBIL_ATTACHMENTS__", JSON.encode!(get_attachments.(:cibil))},
                {"__PAN_ATTACHMENTS__", JSON.encode!(get_attachments.(:pan))},
                {"__KYC_EXTRA_ROWS__", if(kyc_extra_rows == [], do: "", else: "," <> Enum.join(kyc_extra_rows, ","))}
              ]

              {:ok, Enum.reduce(replacements, template, fn {marker, value}, acc -> String.replace(acc, marker, value) end)}

            {:error, reason} ->
              {:error, reason}
          end
        else
          {:error, "CAM workbook is missing from the inspected case folder"}
        end
      end

      complete_creation_stage = fn result ->
        case Map.get(result, "application_id") do
          application_id when is_binary(application_id) and application_id != "" ->
            update_result =
              Dash.NetworkUtils.update_version(
                fn current_product ->
                  application = Dash.Applications.get_application!(application_id)
                  completed_stage = "Application Creation"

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

                  stages_meta =
                    if is_map(application.stages_meta), do: application.stages_meta, else: %{}

                  application
                  |> Dash.Applications.change_application(%{
                    "completed_stage" => completed_stage,
                    "stages_meta" => Map.put(stages_meta, completed_stage, stage_meta),
                    "version" => current_product.version
                  })
                  |> Dash.Applications.update_application()
                end,
                product_id,
                :application_only
              )

            case update_result do
              {:ok, {:ok, %Dash.Applications.Application{}}} -> {:ok, result}
              {:ok, %Dash.Applications.Application{}} -> {:ok, result}
              %Dash.Applications.Application{} -> {:ok, result}
              other -> {:error, Map.merge(result, %{"status" => "failed", "error" => inspect(other)})}
            end

          _ ->
            {:error, Map.merge(result, %{"status" => "failed", "error" => "CAM extraction returned no application_id"})}
        end
      end

      file_steps =
        cam_files
        |> Enum.with_index(1)
        |> Enum.map(fn {file_entry, index} ->
          [
            "extract_cam_#{index}",
            "Create EPL application #{index}",
            [["approval_gate"]],
            fn _wi, step_results, message, ctx ->
              case Map.fetch!(step_results, "approval_gate")["decision"] do
                "Reject" ->
                  {:ok, %{"status" => "skipped", "filename" => file_entry["filename"]}}

                _approved ->
                  step_id = "extract_cam_#{index}"

                  case Dash.MetaFlows.Extensions.Extractor.finish_async_extract_file(message) do
                    {:ok, result} ->
                      result = normalize_result.(result)

                      case complete_creation_stage.(result) do
                        {:ok, completed} -> {:ok, with_render.(completed)}
                        {:error, failed} -> {:error, with_render.(failed)}
                      end

                    {:error, result} ->
                      {:error, with_render.(Map.put(normalize_result.(result), "status", "failed"))}

                    :not_async_extract_result ->
                      case build_case_template.(file_entry) do
                        {:ok, case_template} ->
                          case Dash.MetaFlows.Extensions.Extractor.start_async_extract_file(
                                 file_entry,
                                 product_id,
                                 case_template,
                                 ctx.run_id,
                                 step_id,
                                 %{orchestrator: ctx.orchestrator}
                               ) do
                            {:waiting, wait_spec, result} ->
                              {:waiting, wait_spec, with_render.(result)}

                            {:error, result} ->
                              {:error, with_render.(Map.put(normalize_result.(result), "status", "failed"))}

                            other ->
                              other
                          end

                        {:error, reason} ->
                          {:error, with_render.(%{"status" => "failed", "filename" => file_entry["filename"], "error" => inspect(reason)})}
                      end
                  end
              end
            end
          ]
        end)

      file_step_ids = Enum.map(file_steps, fn [step_id | _rest] -> step_id end)
      summary_dependencies = ["approval_gate" | file_step_ids]

      [
        [
          [
            "inspect_zip",
            "Inspect EPL CAM ZIP",
            [[]],
            fn wi, _step_results, _message, ctx ->
              case Dash.MetaFlows.Extensions.Extractor.inspect_zip(wi, %{
                     run_id: ctx.run_id,
                     zip_path: ["cam_batch", "files"]
                   }) do
                {:ok, result} -> {:ok, result}
                {:error, reason} -> {:failed, normalize_result.(reason)}
              end
            end
          ],
          [
            "approval_gate",
            "Approve EPL application creation",
            [["inspect_zip"]],
            fn _wi, _step_results, message, _ctx ->
              decision = if is_map(message), do: Map.get(message, "form_result"), else: nil

              if is_map(decision) and decision["decision"] in ["Approve", "Reject"] do
                {:ok, decision}
              else
                {:waiting, ["form", unquote(approval_form_encoded)], %{"status" => "waiting"}}
              end
            end
          ]
        ] ++
          file_steps ++
          [
            [
              "create_batch",
              "Summarize EPL application creation",
              [summary_dependencies],
              fn _wi, step_results, _message, _ctx ->
                approval = Map.fetch!(step_results, "approval_gate")

                results =
                  step_results
                  |> Enum.filter(fn {step_id, _result} -> String.starts_with?(step_id, "extract_cam_") end)
                  |> Enum.sort_by(fn {step_id, _result} ->
                    step_id
                    |> String.replace_prefix("extract_cam_", "")
                    |> Integer.parse()
                    |> case do
                      {index, ""} -> index
                      _ -> 0
                    end
                  end)
                  |> Enum.map(fn {_step_id, result} -> result end)

                succeeded = Enum.count(results, &(Map.get(&1, "status") == "success"))
                failed = Enum.count(results, &(Map.get(&1, "status") == "failed"))

                summary = %{
                  "status" => if(approval["decision"] == "Reject", do: "rejected", else: "completed"),
                  "decision" => approval["decision"],
                  "total" => length(results),
                  "succeeded" => succeeded,
                  "failed" => failed,
                  "results" => results
                }

                Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(inspect_result)
                summary = Map.put(summary, "render_component", result_render.(summary))

                if length(cam_files) == 0 or failed > 0 do
                  {:failed, Map.put(summary, "status", "failed")}
                else
                  Dash.MetaFlows.Extensions.StepSummary.terminal_result(summary)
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
