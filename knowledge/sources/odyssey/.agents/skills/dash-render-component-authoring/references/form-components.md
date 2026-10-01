# Form component patterns

## `action_form`

Use one existing `ActionForm` target when a user creates or edits one record. Inspect that target module first. Supply only assigns it actually reads:

```elixir
["action_form", %{
  target_module: ExistingFormComponent,
  inner_id: "invoice",
  action: :edit,
  layout_key: "invoices",
  module_assigns: %{application_id: application.id, invoice_id: invoice.id}
}]
```

Prefer stable IDs across task boundaries. A local `table_form.on_edit` callback may pass the selected record because it stays in the same render cycle.

## `table_form`

Use `table_form` when one screen needs a collection and an existing create/edit form. Its options are:

- `title`: visible table title;
- `records`: list, map, nil, `fn application -> ... end`, or `fn application, current_user -> ... end`;
- `columns`: atom fields, `{label, field}`, or maps with `label` and `field`/arity-1 `render`;
- `row_id`: stable atom/string field or arity-1 function; defaults to `id`;
- `form.action_form`: base assigns accepted by `ActionForm`;
- `form.on_new`: arity-1 callback receiving the render context;
- `form.on_edit`: arity-2 callback receiving the selected record and context.

The context contains `application`, `current_user`, role/permission values, and outbound values. Return only `action`, `module_assigns`, and other real `ActionForm` options needed by the existing target.

An attachment column uses `type: :attachments` and either `field` or an `attachments` callback. Values may be lists or maps. Standard attachment maps can provide `name`/`client_name`, `preview_link`, `download_link`, `copy_link`, and `mime`; use custom link/name callbacks only when the stored value cannot provide them.

Do not generate unstable IDs with `System.unique_integer/1` for persisted records. Do not use `table_form` merely to display data; use `table` for a read-only matrix.

## `CompoundFormComponent`

There is no `"compound_form"` renderer type. Embed the current component explicitly:

```elixir
["live_component", %{
  module: DashWeb.Components.Actions.CompoundFormComponent,
  id: "application-party-forms",
  application: application,
  current_user: current_user,
  container_class: "bg-base-100 text-base-content p-4 pb-16",
  save_button_container_class: "flex justify-end border-t border-base-300 p-4",
  form_data: %{forms: forms}
}]
```

Each item in `forms` describes one existing Ecto schema operation. Reuse a current FOS form-template function when available. Current forms commonly include:

- `title`, `struct_module`, `data`, `layout`, `action`, and `entity_name`;
- either `on_submit` or the component's current changeset/create/update callback set;
- optional `udf_schema`, `required_fields`, event names, and audit-log callbacks only when the existing save path requires them.

Layout entries are `[field_name, label, type]`. Supported current types include `text`, `string`, `textarea`, `geotag`, `decimal`, `float`, `integer`, `utc_datetime`, `native_datetime`, `boolean`, `files`, `["options", values]`, `["options", "many", values]`, `udf`, and `["assoc", nested_fields]`.

Do not guess schema modules, changeset functions, save callbacks, audit behavior, or association fields. Copy the smallest matching existing template and replace only the product-specific fields. Use a compound form only when the records must validate and save together; otherwise use one `action_form` or `table_form`.
