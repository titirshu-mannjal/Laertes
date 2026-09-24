# Upload this configuration with the exact client filename export_application.exs.

template_export = fn source_name ->
  selector =
    "(if .application then .application else . end) as $app | " <>
      "[$app.product.export_application_templates // {} | " <>
      "to_entries[] | .value | select(.client_name == #{Dash.JSON.encode!(source_name)})]"

  [
    "for_each",
    [{:jq, selector}, "template"],
    [
      [
        "pipe",
        [
          ["export_template", {:jq, ".template"}],
          ["rename", {:jq, ".output"}, source_name]
        ]
      ]
    ]
  ]
end

export_template_folder = [
  "folder",
  "Export Templates",
  [
    template_export.("Gold_Loan_Lender_Export_Template.xlsx"),
    template_export.("Gold_Loan_Assay_Certificate.docx"),
    template_export.("Saksham_KYC.pdf"),
    template_export.("Ananya_KYC.pdf"),
    template_export.("Business_PAN_Synthetic.pdf"),
    template_export.("Business_Address_and_GST_Synthetic.pdf")
  ]
]

customize_export = fn customize_export, node ->
  case node do
    ["download_link", children] ->
      ["download_link", Enum.map(children, &customize_export.(customize_export, &1))]

    ["download_link", children, opts] ->
      ["download_link", Enum.map(children, &customize_export.(customize_export, &1)), opts]

    ["zip", name, children] ->
      children =
        children
        |> Enum.reject(fn
          ["folder", "Export Templates" | _rest] -> true
          ["folder", "Exported Templates" | _rest] -> true
          _other -> false
        end)
        |> Enum.map(&customize_export.(customize_export, &1))

      ["zip", name, [export_template_folder | children]]

    ["zip", name, children, opts] ->
      children =
        children
        |> Enum.reject(fn
          ["folder", "Export Templates" | _rest] -> true
          ["folder", "Exported Templates" | _rest] -> true
          _other -> false
        end)
        |> Enum.map(&customize_export.(customize_export, &1))

      ["zip", name, [export_template_folder | children], opts]

    ["folder", name, children] ->
      ["folder", name, Enum.map(children, &customize_export.(customize_export, &1))]

    ["folder", name, children, opts] ->
      ["folder", name, Enum.map(children, &customize_export.(customize_export, &1)), opts]

    ["for_each", binding, children] ->
      ["for_each", binding, Enum.map(children, &customize_export.(customize_export, &1))]

    other ->
      other
  end
end

application
|> Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(current_user, [])
|> then(&customize_export.(customize_export, &1))
