#!/usr/bin/env elixir

# Smoke-check the encoded case-pack task view without a running Dash instance:
# elixir scripts/check_ardent_case_pack_task_view.exs

defmodule Dash.Applications.Helpers.Tasks.AttachmentHelpers do
  def column(key), do: ["text", key]
end

defmodule CasePackBreSmokeHelpers do
  def check(info, _name, _status, _options), do: info
  def summary(info, title, :table, rows), do: Map.put(info, :case_pack_summary_test, {title, rows})
end

form_modules = [
  {"Company", ["KycInfoLive", "BusinessInfoLive", "CompanyBankAccountLive", "CompanyITRAndFinancialsLive", "CompanyGSTReturnLive"]},
  {"PartnershipFirm", ["KycInfoLive", "BusinessInfoLive", "PartnershipFirmBankAccountLive", "PartnershipFirmITRAndFinancialLive", "PartnershipFirmGSTReturnLive"]},
  {"SoleProprietorship", ["KycInfoLive", "BusinessInfoLive", "SoleProprietorshipBankAccountLive", "SoleProprietorshipITRAndFinancialsLive", "SoleProprietorshipGSTReturnLive"]}
]

Enum.each(form_modules, fn {namespace, forms} ->
  Enum.each(forms, fn form ->
    Module.create(
      Module.concat(["DashWeb", namespace, form, "FormComponent"]),
      quote(do: nil),
      Macro.Env.location(__ENV__)
    )
  end)
end)

config_path =
  Path.join([
    __DIR__,
    "..",
    "Demo Config V2",
    "Demo Configs",
    "demo-originator.mannjal",
    "Ardent_New_Flow",
    "metaflows",
    "ardent_crm_import_workflow.updated.exs"
  ])

{_config, binding} = Code.eval_file(config_path)
encoded_view = Keyword.fetch!(binding, :case_pack_review_view_encoded)
{view, _binding} = Code.eval_string(Base.decode64!(encoded_view))

entity = fn prefix, id, name ->
  Map.merge(%{id: id, name: name}, %{
    String.to_atom(prefix <> "_kyc_info") => [%{id: id <> "-kyc", document_type: "PAN"}],
    String.to_atom(prefix <> "_business_info") => [%{id: id <> "-business", business_name: name}],
    String.to_atom(prefix <> "_financial_info") => %{
      :id => id <> "-financial",
      String.to_atom(prefix <> "_bank_accounts") => [%{id: id <> "-bank", bank_name: "Test Bank"}],
      String.to_atom(prefix <> "_itr_and_financials") => [%{id: id <> "-itr", financial_year: "FY25"}],
      String.to_atom(prefix <> "_gst") => %{
        :id => id <> "-gst",
        String.to_atom(prefix <> "_gst_returns") => [%{id: id <> "-gst-return"}]
      }
    }
  })
end

application = %{
  id: "app-test",
  product_id: "product-test",
  primary_borrower: "Test borrower",
  udfd: %{"Case Pack Checklist" => %{"decision" => "CANNOT_PROCEED", "items" => []}},
  companies: [entity.("company", "company-test", "Test Company")],
  partnership_firms: [entity.("partnership_firm", "firm-test", "Test Firm")],
  sole_proprietorships: [entity.("sole_proprietorship", "sp-test", "Test Proprietor")]
}

rendered = view.(application, nil)
[_task_id, _task_title, ["tabs", task_tabs]] = hd(rendered)
unless Enum.map(task_tabs, &hd/1) == ["checklist", "application", "kyc", "business / premises", "banking", "income"], do: raise("task section tabs are missing or out of order")
walk = fn walk, value ->
  cond do
    is_list(value) -> Enum.flat_map(value, &walk.(walk, &1))
    is_tuple(value) -> value |> Tuple.to_list() |> Enum.flat_map(&walk.(walk, &1))
    is_map(value) -> Enum.flat_map(value, fn {key, child} -> walk.(walk, key) ++ walk.(walk, child) end)
    is_atom(value) -> [value]
    true -> []
  end
end

rendered_modules = walk.(walk, rendered) |> MapSet.new()
expected_modules = [
  "DashWeb.ProductApplicationLive.FormComponent",
  "DashWeb.Company.KycInfoLive.FormComponent",
  "DashWeb.Company.BusinessInfoLive.FormComponent",
  "DashWeb.Company.CompanyBankAccountLive.FormComponent",
  "DashWeb.Company.CompanyITRAndFinancialsLive.FormComponent",
  "DashWeb.Company.CompanyGSTReturnLive.FormComponent",
  "DashWeb.PartnershipFirm.KycInfoLive.FormComponent",
  "DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent",
  "DashWeb.PartnershipFirm.PartnershipFirmBankAccountLive.FormComponent",
  "DashWeb.PartnershipFirm.PartnershipFirmITRAndFinancialLive.FormComponent",
  "DashWeb.PartnershipFirm.PartnershipFirmGSTReturnLive.FormComponent",
  "DashWeb.SoleProprietorship.KycInfoLive.FormComponent",
  "DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent",
  "DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent",
  "DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.FormComponent",
  "DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.FormComponent"
]

Enum.each(expected_modules, fn module_name ->
  module = Module.concat(String.split(module_name, "."))
  unless MapSet.member?(rendered_modules, module), do: raise("missing task form: #{module_name}")
end)

summary_path = Path.expand(Path.join([Path.dirname(config_path), "..", "actions", "case_pack_checklist_bre.exs"]))
items = ["KYC", "Application", "Business Registration", "Premises", "Banking", "Income"]
  |> Enum.map(&%{"section" => &1, "requirement" => "Review", "status" => "REVIEW"})
summary_info = %{application: %{
  id: "app-test",
  product_id: "product-test",
  companies: [Map.put(hd(application.companies), :id, "company-test")],
  partnership_firms: application.partnership_firms,
  sole_proprietorships: application.sole_proprietorships,
  product: %{},
  udfd: %{"Case Pack Checklist" => %{"decision" => "REVIEW", "items" => items}}
}}
{summary_result, _binding} =
  Code.eval_string("import CasePackBreSmokeHelpers\n" <> File.read!(summary_path), info: summary_info)

{_title, [header | rows]} = Map.fetch!(summary_result, :case_pack_summary_test)
unless Enum.at(header, 1) == "Section location" and length(rows) == length(items), do: raise("summary location column missing")
Enum.zip(items, rows) |> Enum.each(fn {item, row} ->
  section = item["section"]
  ["form", label, encoded_form] = Enum.at(row, 1)
  expected_label = if section == "Application", do: "App", else: if(section in ["Business Registration", "Premises"], do: "Business", else: if(section == "Banking", do: "Bank", else: section))
  unless label == expected_label, do: raise("bad location button label for #{section}")
  {form_fn, _} = Code.eval_string(Base.decode64!(encoded_form))
  form_payload = form_fn.(summary_info.application, nil)
  form_modules = walk.(walk, form_payload) |> MapSet.new()
  expected_section_modules = case expected_label do
    "App" -> [DashWeb.ProductApplicationLive.FormComponent]
    "KYC" -> [DashWeb.Company.KycInfoLive.FormComponent, DashWeb.PartnershipFirm.KycInfoLive.FormComponent, DashWeb.SoleProprietorship.KycInfoLive.FormComponent]
    "Business" -> [DashWeb.Company.BusinessInfoLive.FormComponent, DashWeb.PartnershipFirm.BusinessInfoLive.FormComponent, DashWeb.SoleProprietorship.BusinessInfoLive.FormComponent]
    "Bank" -> [DashWeb.Company.CompanyBankAccountLive.FormComponent, DashWeb.PartnershipFirm.PartnershipFirmBankAccountLive.FormComponent, DashWeb.SoleProprietorship.SoleProprietorshipBankAccountLive.FormComponent]
    "Income" -> [DashWeb.Company.CompanyITRAndFinancialsLive.FormComponent, DashWeb.Company.CompanyGSTReturnLive.FormComponent, DashWeb.PartnershipFirm.PartnershipFirmITRAndFinancialLive.FormComponent, DashWeb.PartnershipFirm.PartnershipFirmGSTReturnLive.FormComponent, DashWeb.SoleProprietorship.SoleProprietorshipITRAndFinancialsLive.FormComponent, DashWeb.SoleProprietorship.SoleProprietorshipGSTReturnLive.FormComponent]
  end
  Enum.each(expected_section_modules, fn module ->
    unless MapSet.member?(form_modules, module), do: raise("missing #{expected_label} form module #{inspect(module)}")
  end)
end)

IO.puts("PASS: task section forms and summary location buttons cover the supported entity families")
