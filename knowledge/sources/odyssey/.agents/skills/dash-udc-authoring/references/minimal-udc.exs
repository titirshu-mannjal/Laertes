udf = %{
  "application" => [
    %{
      "name" => "applicant_reference",
      "type" => "text",
      "label" => "Applicant reference"
    }
  ]
}

uds = %{}

udl = %{
  "application" => [
    ["udfd", "Additional fields", "udf"]
  ],
  "application_listing" => [
    ["lender_unique_id", "Application ID"],
    ["status", "Status", ["options", ["new", "in_review", "approved"]]]
  ]
}

stages = [
  [
    "Application Review",
    [
      [
        1,
        "collect_documents",
        "Collect documents",
        "Confirm the required documents are present",
        "review",
        ["maker:role:reviewer"],
        [],
        []
      ],
      [
        2,
        "review_application**",
        "Review application",
        "Check the submitted details and record a decision",
        "review",
        ["maker:role:reviewer", "checker:role:approver"],
        [],
        ["collect_documents"],
        "1d"
      ]
    ]
  ],
  ["Approved", []]
]
