---
name: dash-udc-attested-modules
description: Dash platform modules and resources verified against refs/ — safe to use in a UDC without inventing names
metadata: 
  node_type: memory
  type: reference
  originSessionId: 6422f00b-f70f-42fa-8187-9cd9c3d523f2
  modified: 2026-08-12T06:13:13.520Z
---

Extracted by grepping `refs/UBL_udc.exs` + `refs/UDV_udc - Copy1.exs` for
`target_module:`, `module:`, `.default_layout` and by walking the nested
`has_many`/`has_one`/`assoc` trees in `refs/master_schema.json`.

**Attested FormComponents beyond the ones CLAUDE.md lists:**
`DashWeb.InsuranceLive.FormComponent` (layout_key `"insurance"`,
module_assigns needs `sanction_details_id`, record assign `:insurance`) ·
`DashWeb.SanctionLetterFeeLive.FormComponent` ·
`DashWeb.SoleProprietorship.VerificationDetailsLive.FormComponent` +
`.Utils.default_layout()` · `DashWeb.DeviationsLive.FormComponent`
(layout_key `"deviations"`, hand-written layout).

**Attested live_components / helpers:**
`DashWeb.ProductApplicationLive.ExportApplicationDocumentsComponent` ·
`DashWeb.Workflows.Esign.ShowComponent` ·
`DashWeb.Workflows.Esign.DocumentTypeConfig.type_from_extension/1` ·
`DashWeb.Workflows.ScoreMeBSA.ShowComponent` ·
`Dash.Integrations.get_workflow_details_by_type_and_stub/2` ·
`Dash.Automation.Helpers.DocumentExportHelper.export_documents_config/3` ·
`DashWeb.SanctionDetailsLive.ShowEmbedded`.

**NOT attested anywhere** (must be bound once with a loud comment):
`DashWeb.PropertyInfoLive.FormComponent` · `DashWeb.QueryLive.FormComponent`.
There is no `PropertyInfoLive.Utils`, `InsuranceLive.Utils` or
`SanctionLetterFeeLive.Utils` — those layouts must be hand-written.

**master_schema.json is a nested layout tree, not a flat list.** A walker that
only looks for `"assoc"` sees nothing; the top level uses `"has_many"` /
`"has_one"` with children at `t[1]`. Real sub-resources worth knowing:
`sanction_details.insurance` (12 cols incl. `deduction_applicable`,
`insured_for`, `percentage_of_coverage_of_collateral_or_loan`) ·
`sanction_details.sanction_letter_fees` (has `stage_of_payment`, fee_type
options Bounce/Foreclosure/Part Payment/Collection Visit) ·
`disbursal_details.disbursal_bank_account` (beneficiary_* + transaction_type) ·
`property_info.borrower_property_shares` (`ownership_share`, udfd type is
`"map"` not `"udf"`) · `property_info` also has `distress_value`,
`legal_status`, `technical_status`, `tpc_reference`, `visit_by/on/at`.

Related: [[gold-loan-udc-rbac-category-arithmetic]]
