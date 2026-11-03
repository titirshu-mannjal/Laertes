# MHFCL sanction approver role stub.
# A real MHFCL user must hold this role before the product is tested or uploaded.

permissions = %{
  "Sanction Decision" => %{
    "application" => ["read", "update"],
    "summary" => ["read"],
    "actions" => []
  }
}

permissions
