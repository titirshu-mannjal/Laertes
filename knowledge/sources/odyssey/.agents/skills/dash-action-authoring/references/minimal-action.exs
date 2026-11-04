reference = Map.get(info.application.udfd || %{}, "applicant_reference")
reference_present? = reference not in [nil, ""]

info =
  check(
    info,
    "Applicant reference",
    if(reference_present?, do: :passed, else: :failed),
    required: true
  )

details = [
  ["Field", "Value"],
  ["Applicant reference", reference || "Not supplied"]
]

info = summary(info, "Application details", :table, details)
