# Read-only role file
permissions = %{
  "Application Review" => %{
    "application" => ["read"],
    "summary" => ["read"],
    "actions" => []
  }
}

# Maker/checker role file; use this map instead of the map above.
permissions = %{
  "Application Review" => %{
    "application" => ["read", "update"],
    "summary" => ["read"],
    "actions" => [
      "ASSIGN_TASK|Application Review|maker",
      "ASSIGN_TASK|Application Review|checker"
    ]
  }
}
