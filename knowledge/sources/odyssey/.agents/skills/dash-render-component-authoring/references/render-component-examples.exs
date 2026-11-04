# One example of every named Dash RenderComponent payload type.
# These are independent examples, not one screen to copy wholesale.

examples = %{
  badge: ["badge", "success", "Approved"],
  visualization: ["visualization", ["Volume", %{mark: "bar", data: %{values: []}}]],
  list: ["list", ["Applicant", [["Name", "Asha"], ["Status", "Active"]]]],
  text: ["text", "Review complete"],
  button_link: ["button_link", "Open application", "/applications/example"],
  layout: ["layout", "Decision", ["text", "Approved"]],
  rows: ["rows", [["text", "One"], ["text", "Two"]]],
  column: ["column", "Details", ["text", "Current value"]],
  multi: ["multi", [["text", "Status"], ["badge", "success", "Approved"]]],
  action_button: ["action_button", "Refresh", %{application_id: "example"}, fn _ -> :ok end],
  split_pane: ["split_pane", ["review", ["text", "Facts"], ["text", "Decision"]]],
  live_component: [
    "live_component",
    %{module: ExistingLiveComponent, id: "existing-component", record_id: "example"}
  ],
  action_form: [
    "action_form",
    %{
      target_module: ExistingFormComponent,
      inner_id: "record-example",
      action: :edit,
      layout_key: "records",
      module_assigns: %{record_id: "example"}
    }
  ],
  table_form: [
    "table_form",
    %{
      title: "Contacts",
      records: fn application, _user -> application.contacts || [] end,
      row_id: :id,
      columns: [
        %{label: "Name", field: :name},
        %{label: "Email", field: :email}
      ],
      form: %{
        action_form: %{
          target_module: ExistingContactFormComponent,
          inner_id: "contact",
          layout_key: "contacts",
          module_assigns: %{}
        },
        on_new: fn context ->
          %{action: :new, module_assigns: %{application_id: context.application.id}}
        end,
        on_edit: fn contact, context ->
          %{
            action: :edit,
            module_assigns: %{application_id: context.application.id, contact: contact}
          }
        end
      }
    }
  ],
  steps: [
    "steps",
    [
      ["collect", ["text", "Collect"], ["text", "Collect documents"]],
      ["review", ["text", "Review"], ["text", "Review documents"]]
    ]
  ],
  tabs: [
    "tabs",
    [
      ["facts", ["text", "Facts"], ["list", ["Facts", [["Status", "Ready"]]]]],
      ["history", ["text", "History"], ["text", "No prior events"]]
    ]
  ],
  table: ["table", ["Contacts", [["Name", "Email"], ["Asha", "asha@example.test"]]]]
}

dynamic_text = fn application, current_user ->
  ["text", "Application #{application.id} viewed by #{current_user.id}"]
end

{examples, dynamic_text}
