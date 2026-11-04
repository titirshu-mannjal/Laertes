product_id = "replace-with-product-id"

document_tags = ["Identity", "Income"]
udf = %{}
udl = %{}
custom_messages = %{}

overview = fn application, current_user ->
  application_id = Map.get(application, :id) || Map.get(application, "id")
  reviewer = Map.get(current_user, :email) || Map.get(current_user, "email") || "Unassigned"

  [
    "multi",
    [
      ["text", "Application #{application_id}"],
      ["list", ["Review", [["Reviewer", reviewer], ["Status", "In progress"]]]]
    ]
  ]
end

documents = fn application, _current_user ->
  rows =
    (Map.get(application, :documents) || Map.get(application, "documents") || [])
    |> List.wrap()
    |> Enum.map(fn document ->
      [
        Map.get(document, :name) || Map.get(document, "name") || "Unnamed",
        Map.get(document, :status) || Map.get(document, "status") || "Unknown"
      ]
    end)

  ["table", ["Documents", [["Document", "Status"] | rows]]]
end

actions = fn application, current_user ->
  [
    ["overview", ["text", "Overview"], overview.(application, current_user)],
    ["documents", ["text", "Documents"], documents.(application, current_user)]
  ]
end
