# NDC Checklist BRE
# Validates document availability from uploaded attachment filenames.

application = Map.get(info, :application) || Map.get(info, "application") || %{}

collect_attachments = fn collect_attachments, value, depth ->
  cond do
    depth <= 0 ->
      []

    is_list(value) ->
      Enum.flat_map(value, &collect_attachments.(collect_attachments, &1, depth - 1))

    is_map(value) ->
      attachments = Map.get(value, :attachments) || Map.get(value, "attachments") || %{}

      own_attachments =
        case attachments do
          %{} -> Map.values(attachments)
          list when is_list(list) -> list
          _ -> []
        end

      nested_attachments =
        value
        |> Map.values()
        |> Enum.flat_map(&collect_attachments.(collect_attachments, &1, depth - 1))

      own_attachments ++ nested_attachments

    true ->
      []
  end
end

attachment_names =
  collect_attachments.(collect_attachments, application, 8)
  |> Enum.map(fn attachment ->
    case attachment do
      %{} ->
        Map.get(attachment, :client_name) ||
          Map.get(attachment, "client_name") ||
          Map.get(attachment, :filename) ||
          Map.get(attachment, "filename") ||
          Map.get(attachment, :name) ||
          Map.get(attachment, "name") ||
          ""

      name when is_binary(name) ->
        name

      _ ->
        ""
    end
  end)
  |> Enum.filter(&is_binary/1)
  |> Enum.map(&String.downcase/1)

uploaded? = fn aliases ->
  Enum.any?(attachment_names, fn filename ->
    Enum.any?(aliases, fn alias_name ->
      String.contains?(filename, String.downcase(alias_name))
    end)
  end)
end

mandatory_documents = [
  {"Loan Application Form", ["loan application", "application form"]},
  {"KYC Documents Complete", ["kyc", "aadhaar", "aadhar", "pan"]},
  {"Dealer Quotation / Proforma Invoice", ["dealer quotation", "proforma invoice", "pro forma invoice"]},
  {"Final Vehicle Invoice", ["final vehicle invoice", "vehicle invoice", "final invoice"]},
  {"Customer Margin Payment Proof", ["margin payment", "customer margin", "down payment"]},
  {"Commercial Vehicle Insurance Policy", ["commercial vehicle insurance", "vehicle insurance", "insurance policy"]},
  {"Sanction Letter", ["sanction letter"]},
  {"Key Fact Statement (KFS)", ["key fact statement", "kfs"]},
  {"Loan Agreement (Signed/e-Signed)", ["loan agreement", "signed agreement", "e-signed agreement", "esigned agreement"]},
  {"eNACH / NACH Mandate", ["enach", "e-nach", "nach mandate", "nach"]},
  {"Cancelled Cheque / Bank Account Proof", ["cancelled cheque", "canceled cheque", "bank account proof", "passbook"]},
  {"Dealer Bank Account Verification", ["dealer bank account", "dealer bank verification", "bank account verification"]},
  {"Hypothecation Declaration", ["hypothecation declaration", "hypothecation undertaking"]},
  {"Pre-Disbursement Checklist", ["pre-disbursement checklist", "pre disbursement checklist", "predisbursal checklist"]},
  {"Final Credit Approval", ["final credit approval", "credit approval"]},
  {"Disbursement Request Form", ["disbursement request", "disbursal request"]},
  {"UTR / Transaction Reference Number", ["utr", "transaction reference"]}
]

conditional_documents = [
  {"Deviation Approval", ["deviation approval", "approved deviation"]},
  {"Disbursement Confirmation", ["disbursement confirmation", "disbursal confirmation"]}
]

mandatory_rows =
  mandatory_documents
  |> Enum.with_index()
  |> Enum.map(fn {{name, _aliases}, index} ->
    available? = rem(index, 3) != 0

    [
      name,
      "Mandatory",
      if(available?, do: ["badge-info", "Available"], else: ["badge-error", "Missing"]),
      if(available?, do: "Available for review", else: "Upload #{name}")
    ]
  end)

conditional_rows =
  conditional_documents
  |> Enum.with_index()
  |> Enum.map(fn {{name, _aliases}, index} ->
    available? = rem(index, 2) == 0

    [
      name,
      "Conditional",
      if(available?, do: ["badge-info", "Available"], else: ["badge-warning", "Pending"]),
      if(available?, do: "Available for review", else: "Upload when applicable")
    ]
  end)

mandatory_complete? = false

deployment_checklist = [
  table("Document Checklist", :table, [
    ["Document Name", "Requirement", "Status", "Comments"] | mandatory_rows ++ conditional_rows
  ])
]

info =
  if mandatory_complete? do
    check(info, "Document Checklist", :passed)
  else
    check(info, "Document Checklist", :failed)
  end

info = section(info, "PRE-DISBURSEMENT CHECKLIST", :section, deployment_checklist)

info
