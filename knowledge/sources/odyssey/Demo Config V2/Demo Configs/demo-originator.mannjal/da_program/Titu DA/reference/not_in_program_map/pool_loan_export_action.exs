# DA Pool Loan: stage action 'Loan Export', bound to stage Pool (plan s5.3). Status DRAFT; PROVE P-14.
# Built by assembling: B SBL actions/bre.exs l.734-742 (role+stage permission lookup), corporate_banking/company_udc.exs l.4031-4054
# (export body) and B SBL bre.exs No-permission block. The grant string is 'Export Full Application' (plan s6.2 EXPORT).

full_application_export_ast = quote do
  fn application, user ->
    user_role = Dash.Roles.get_user_role!(user.id, application.product_id)
    role_info = Map.get(user_role || %{}, :role, %{})
    current_stage = Dash.Applications.get_current_stage(application)
    role_permissions = role_info |> Map.get(:permissions, %{})
    stage_permissions = role_permissions |> Map.get(current_stage, %{})
    act_permissions = stage_permissions |> Map.get("actions", [])
    has_full_export_permission = "Export Full Application" in act_permissions
    if has_full_export_permission do
      [
        [
          "export_application",
          ["text", "Export Full Application"],
          [
            "multi",
            [
              [
                "text",
                "Complete application export with all documents (Application Exports, attachments, Loan Requirement, Loan Application Fees, Vehicle Info, Workflow Details, Messages, Queries, Property Info, Sanction Details, Disbursal Details, Sole Proprietorships).",
                [class: "text-sm text-amber-600 bg-amber-50 p-4 rounded-lg border border-amber-200"]
              ],
              [
                "live_component",
                %{
                  module: DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent,
                  id: "full-export-#{application.id}-#{Ecto.UUID.generate()}",
                  export_documents_config: Dash.Automation.Helpers.DocumentExportHelper.export_documents_config(application, user, [])
                }
              ]
            ]
          ]
        ]
      ]
    else
      [
        [
          "export_application",
          ["text", "Export Full Application"],
          ["text", "No permission to export full application" ] ]
      ]
    end
  end
end
full_application_export_encoded = full_application_export_ast |> Macro.to_string() |> Base.encode64()

summary_title = ["BRE/Action", "Result", "Status", "Actions/Next Steps", "Policy Reference"]
# summary/4 arguments are PROVE (P-14); precedent row: B SBL actions/bre.exs l.3373
info = summary(info, "Loan Export", :table, [summary_title, ["Export Full Application", "Full application export", ["badge-info", "Action"], ["form", "Full Application Download", full_application_export_encoded], "Export"]])
info
