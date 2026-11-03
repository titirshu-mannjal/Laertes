# Originator Data Maker — current stage-keyed Odyssey role shape.
# The same role handles O-T1 in Data Capture and O-T2 in Base Validation.
permissions = %{
  "Application Creation" => %{
    "application" => ["read", "update"],
    "summary" => [],
    "actions" => []
  },
  "Data Capture" => %{
    "application" => ["read", "update"],
    "summary" => ["read"],
    "actions" => []
  },
  "Base Validation" => %{
    "application" => ["read", "update"],
    "summary" => ["read"],
    "actions" => []
  }
}
