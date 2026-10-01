full_application_export_ast = quote do
    fn application, user ->
      export_template_folder = [
        "folder",
        "Export Templates",
        [
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Bank_Upload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Bank_Upload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"BL_Asset.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "BL_Asset.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"BL_FinanceUpload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "BL_FinanceUpload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Branch_upload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Branch_upload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Centre_Upload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Centre_Upload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Contact_Reference.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Contact_Reference.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Customer upload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Customer upload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Disbursement.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Disbursement.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Finance_Payments_EMI.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Finance_Payments_EMI.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"NACHRegistrationUpload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "NACHRegistrationUpload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Vas_Paymts_New.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Vas_Paymts_New.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Vas_upload.xlsx\")]"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Vas_upload.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "((.application.companies // .companies // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"Companies_export_template.xlsx\") or (.client_name == \"Company_export_template.xlsx\"))] else [] end"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Companies_export_template.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "((.application.sole_proprietorships // .sole_proprietorships // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"SoleProp__Export_Template.xlsx\") or (.client_name == \"SoleProp_Export_Template.xlsx\"))] else [] end"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "SoleProp_Export_Template.xlsx"]
                ]
              ]
            ]
          ],
          [
            "for_each",
            [
              {:jq, "((.application.partnership_firms // .partnership_firms // []) | if type == \"array\" then . else (to_entries | map(.value)) end | length) as $n | (if .application then .application else . end) as $app | if $n > 0 then [$app.product.export_application_templates // {} | to_entries[] | .value | select((.client_name == \"Partnership_Export_Template.xlsx\") or (.client_name == \"Partnership_export_template.xlsx\"))] else [] end"},
              "template"
            ],
            [
              [
                "pipe",
                [
                  ["export_template", {:jq, ".template"}],
                  ["rename", {:jq, ".output"}, "Partnership_Export_Template.xlsx"]
                ]
              ]
            ]
          ]
        ]
      ]
      # Same block as in "Export Templates" â€” also injected under each query folder inside Queries/ (see inject_query_template_in_queries).
      query_xlsx_in_query_folder = [
        [
          "for_each",
          [
            {:jq, "[.application.product.export_application_templates // {} | to_entries[] | .value | select(.client_name == \"Query.xlsx\")]"},
            "template"
          ],
          [
            [
              "pipe",
              [
                ["export_template", {:jq, ".template"}],
                ["rename", {:jq, ".output"}, "Query.xlsx"]
              ]
            ]
          ]
        ]
      ]
      default_zip_name = {:jq, "\"\\(.application.primary_borrower)_\\(.application.id).zip\""}
      base_cfg = Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
      # Prepend Export Templates to zip items; work with any structure that has ["zip", name, items]
      prepend_export_templates = fn
        ["zip", zip_name, zip_items] when is_list(zip_items) ->
          existing = Enum.reject(zip_items, fn
            ["folder", "Export Templates" | _] -> true
            ["folder", "Exported Templates" | _] -> true
            _ -> false
          end)
          ["zip", zip_name, [export_template_folder | existing]]
        other ->
          other
      end
      walk_prepend = fn
        walk, ["zip", zip_name, zip_items] when is_list(zip_items) ->
          prepend_export_templates.(["zip", zip_name, zip_items])
        walk, [h | t] ->
          [walk.(walk, h) | Enum.map(t, &walk.(walk, &1))]
        _, term ->
          term
      end
      inject_query_template_in_queries = fn
        walk, ["folder", "Queries", items] when is_list(items) ->
          patched =
            Enum.map(items, fn
              ["for_each", jq, body] when is_list(body) ->
                new_body =
                  Enum.map(body, fn
                    ["folder", folder_jq, children] when is_list(children) ->
                      ["folder", folder_jq, [query_xlsx_in_query_folder | children]]
                    other ->
                      walk.(walk, other)
                  end)
                ["for_each", jq, new_body]
              other ->
                walk.(walk, other)
            end)
          ["folder", "Queries", patched]
        walk, [h | t] when is_list(h) ->
          [walk.(walk, h) | Enum.map(t, &walk.(walk, &1))]
        _, term ->
          term
      end
      export_documents_config =
        cond do
          is_nil(base_cfg) ->
            ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
          is_list(base_cfg) ->
            updated =
              inject_query_template_in_queries.(
                inject_query_template_in_queries,
                walk_prepend.(walk_prepend, base_cfg)
              )
            # If walk didn't find a zip, try get_in fallback
            zip_items = get_in(updated, [Access.at(1), Access.at(0), Access.at(2)])
            if is_list(zip_items) and length(zip_items) > 0 and hd(zip_items) == export_template_folder do
              updated
            else
              zip_items_fallback = get_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)])
              if is_list(zip_items_fallback) do
                existing = Enum.reject(zip_items_fallback, fn
                  ["folder", "Export Templates" | _] -> true
                  ["folder", "Exported Templates" | _] -> true
                  _ -> false
                end)
                merged =
                  put_in(base_cfg, [Access.at(1), Access.at(0), Access.at(2)], [export_template_folder | existing])
                inject_query_template_in_queries.(inject_query_template_in_queries, merged)
              else
                ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
              end
            end
          true ->
            ["download_link", [["zip", default_zip_name, [export_template_folder]]]]
        end
      [
        [
          "export_application",
          ["text", "Export Full Application"],
          [
            "multi",
            [
              [
                "text",
                "Complete application export with all documents (Application Exports, attachments, Loan Requirement, Loan Application Fees, Vehicle Info, Workflow Details, Messages, Queries, Property Info, Sanction Details, Disbursal Details, Companies, Partnership Firms, Sole Proprietorships).",
                [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
              ],
              [
                "live_component",
                %{
                  module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                  id: "full-export-#{application.id}-#{Ecto.UUID.generate()}",
                  export_documents_config: export_documents_config
                }
              ]
            ]
          ]
        ]
      ]
    end
  end
full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()
