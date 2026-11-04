# Supply Chain Finance — Configuration Setup and E2E Test Log

**Run date:** 2026-08-26  
**Purpose:** Team reference for configuration setup, application creation, maker-only end-to-end testing, synthetic data coverage, checks, and known blockers.

## Environments

| Environment | Product | URL |
|---|---|---|
| Dash | `DemoV2Test-SupplyChain` | [Dash product](https://dash.mannjal.com/admin/products/cff6e254-674a-4e72-815f-9d8806d8e570) |
| develnw | `DemoV2Test-SupplyChain` | [develnw product](https://develnw.mannjal.com/products/542fff2c-5cd7-4195-aa5f-cd3e14ad1c39) |

## Source and configuration setup

1. Pulled the `demo_configs_v2` branch and inspected the Supply Chain Finance configuration folder.
2. Reviewed the combined action file:
   - `actions/sc_bre_and_extraction.exs`
3. Split the combined action into two files without deleting or modifying the original:
   - `actions/bre.exs` — original lines 1–513; 513 lines / 25,150 bytes.
   - `actions/cam_extraction.exs` — original lines 514–1,675; 1,162 lines / 55,316 bytes.
   - Original combined file retained: 1,675 lines / 80,466 bytes.
4. Updated the RBAC configuration so the new UI action **Create Application** is available in the Supply Chain Finance RBAC files.
5. Re-uploaded the split action files to both products.

## Uploaded actions

### Dash

- **Document Generation**
  - Description: `Supply Chain Finance BRE`
  - File: `bre.exs`
  - Action ID: `2e0c45a5-6233-49b8-8650-63b5100de9e0`
- **Credit Review and Approval**
  - Description: `Supply Chain Finance CAM extraction`
  - File: `cam_extraction.exs`
  - Action ID: `569b3f4f-f099-4e6f-9539-11f0768c074c`

### develnw

- **Document Generation**
  - Description: `Supply Chain Finance BRE`
  - File: `bre.exs`
  - Action ID: `36f13d5d-5d94-4bbb-ac68-0e3bbcf186e7`
- **Credit Review and Approval**
  - Description: `Supply Chain Finance CAM extraction`
  - File: `cam_extraction.exs`
  - Action ID: `2ff37681-b17b-4e40-821f-684ad1314e54`

Action lists and source-file metadata were read back on both products. No low-code configuration errors were reported during that verification.

## Application under test

- **Product:** Dash `cff6e254-674a-4e72-815f-9d8806d8e570`
- **Application ID:** `cf152c9a-2d7c-4635-ac06-6cf93b539316`
- **Mannjal ID:** `026-634-2286`
- **Application URL:** [Open application checks](https://dash.mannjal.com/products/cff6e254-674a-4e72-815f-9d8806d8e570/applications/cf152c9a-2d7c-4635-ac06-6cf93b539316?subject=checks)
- **Attachment:** `Input Sheet.xlsx` was uploaded and read back as synced.
- **Maker:** Lavanya C / `lavanya.c@mannjal.com`
- **Maker role:** `tm_maker` / `9f611e83-8551-4ce4-9cbb-34532fb59ec2`
- **Checker scope:** Explicitly removed from this run at the user’s request. No checker actions were counted as successful.

## Automated-check history

Before the final E2E run, the split actions were independently rerun:

- CAM extraction in Credit Review and Approval: input-sheet extraction passed.
- BRE in Document Generation: configured policy checks initially failed because required business, KYC/KYB, credit, banking, GST, and transaction fields were absent.

## E2E lifecycle executed

The intended maker lifecycle was followed wherever the configured task allowed it:

`start → open task action → create/update form data → read back → complete`

Borrowers and borrower descendants were not created.

### Credit Review and Approval

Completed using maker callbacks:

1. **Borrower profile review**
   - Started and completed.
   - Created a synthetic non-borrower company to exercise the entity form:
     - `QA Synthetic SupplyCo 2026`
     - Company ID: `03e308f5-51ea-4cc5-a7da-1ee6b33b24a7`
   - Required company fields and UDF values were read back successfully.
2. **KYC/KYB verification and Comercial Bureau Pull**
   - Started and completed.
   - Created and read back synthetic company KYC data:
     - PAN document type
     - QA document UID
     - QA issuer
     - Verified status
     - Self-attested and document-uploaded UDF values.
3. **Transaction data assessment and Bank Statement Analysis**
   - Started and completed.
   - Created/read back:
     - Loan requirement: ₹250,000 / 12 months.
     - Company credit information: synthetic bureau and credit score 780.
     - Company bank account with synthetic QA account details.
4. **Credit approval decision**
   - Started and completed.
   - Created synthetic sanction details with conditional-approval remarks.
5. **Application Export**
   - Started and completed after returning to the Credit Review stage.

### Document Generation

Completed using maker callbacks:

1. **Loan Agreement Execution** — started and completed.
2. **Escrow setup** — started and completed.
3. **Limit request creation and Exposure computation** — started and completed; existing loan requirement and credit records were available for the action.

### Limit Approval

Completed using maker callbacks:

1. **Final approver decision** — started and completed.
2. **Limit activation** — started and completed.

### Invoice Processing

1. Created a synthetic invoice through Dash MCP’s `create_application_entity` resource callback, not the sidebar:
   - Invoice: `QA-INV-2026-001`
   - Invoice ID: `a183dbc9-9d38-41d0-a287-b3bfa0ba1895`
   - Buyer: `QA Buyer Pvt Ltd`
   - Supplier: `QA Synthetic SupplyCo 2026`
   - Taxable amount: ₹100,000
   - GST amount: ₹18,000
   - Verification status: `approved`
2. Read the invoice back and updated the complete exposed invoice field set, including buyer/supplier GSTINs, PO number, invoice type, available limit, dates, amounts, and QA UDF metadata.
3. Created synthetic disbursal details through Dash MCP’s `create_application_entity` resource callback, corresponding to the task’s **Disbursal details** action:
   - Disbursal ID: `8a142da4-53ac-4228-96b1-603ffa22e51a`
   - Amount: ₹100,000
   - Disbursal date: 2026-08-26
   - Status: `ready`
4. **Invoice Financing and Disbursement** was started and completed successfully.
5. **Invoice Processing and validation** was started. The invoice form data persisted, but maker completion remained blocked by the configured Anchor/Checker dependency.
6. Used the browser MCP fallback once for the UI-only **Recalculate tasks** operation because Dash MCP does not expose that operation. The UI confirmed: “Tasks refreshed.”
7. Re-read the task. It remained `in_progress` and later became inactive/disabled after stage transitions.
8. The generated follow-up tasks remained inactive/pending:
   - Record Disbursement
   - Create Repayments

## Query/message coverage

Dash MCP did not expose create-query or reply-message tools, so browser MCP was used only for this unsupported UI surface:

- Created synthetic query: `QA synthetic query: confirm invoice processing data`
- Query ID: `e2659487-f88a-419d-8cdf-bc5c1bd9bbf1`
- Query number: `193-195-3252`
- Posted synthetic reply: `QA synthetic reply: invoice fields reviewed and acknowledged.`
- UI read-back confirmed one reply.

## Stage/check results

Final maker task read-back:

- **11/14 tasks:** `done`
- **1 task:** `in_progress` — Invoice Processing and validation
- **2 tasks:** `pending` and inactive — generated disbursement/repayment follow-ups
- **Checked tasks:** 0 by design because checker scope was removed.

Configured checks were rerun for Credit Review and Approval, Document Generation, Limit Approval, and Invoice Processing.

- Credit Review and Approval: input-sheet extraction passed.
- Document Generation: configured checks failed for both NSR Technologies and the synthetic QA company because additional relationship, GST, KYC/KYB, banking-analysis, and transaction inputs remain unavailable.
- Limit Approval: no configured checks returned.
- Invoice Processing: no configured checks returned.

## Logs and diagnostics

Dash MCP `get_recent_logs` was queried with application/product scope and low-code filtering.

| Instance | Scope | Result |
|---|---|---|
| Dash | Application `cf152c9a-2d7c-4635-ac06-6cf93b539316`, product `cff6e254-674a-4e72-815f-9d8806d8e570` | 0 logs / 0 errors |
| develnw | Product `542fff2c-5cd7-4195-aa5f-cd3e14ad1c39` | 0 logs / 0 errors |

Retention reported by both instances: in-memory logs since instance start.

No error screenshots were required because the final scoped error log queries returned zero errors.

## Known limitations and follow-up

1. The checker workflow was intentionally excluded per the final instruction; task records therefore show `checked: false`.
2. Invoice validation remains gated by the configured Anchor/Checker dependency. Removing checker scope does not remove that dependency from the task definition.
3. The final application remains `Live` at Invoice Processing, with 11/14 maker tasks complete.
4. The develnw product configuration was updated and verified, but the E2E application run documented here was performed against the Dash application only.
5. The original combined action file remains in the repository for rollback/reference; the active split files are `bre.exs` and `cam_extraction.exs`.

## Dashboard configuration and test log

Created two product-scoped dashboards in each environment. Each dashboard uses SQL queries filtered to the corresponding product UUID.

### Created dashboards

| Environment | Dashboard | ID | Preview |
|---|---|---|---|
| Dash | Supply Chain Finance — Overall Portfolio | `ae80086a-f616-4787-92f8-821504039cd5` | [Preview](https://dash.mannjal.com/dashboards/ae80086a-f616-4787-92f8-821504039cd5) |
| Dash | Supply Chain Finance — Checks & Summary Health | `0c0b9bf8-42cc-4de9-a962-4db986bc6b17` | [Preview](https://dash.mannjal.com/dashboards/0c0b9bf8-42cc-4de9-a962-4db986bc6b17) |
| develnw | Supply Chain Finance — Overall Portfolio | `53ca5cfe-2f76-4c2a-8236-c7a089fb75c0` | [Preview](https://develnw.mannjal.com/dashboards/53ca5cfe-2f76-4c2a-8236-c7a089fb75c0) |
| develnw | Supply Chain Finance — Checks & Summary Health | `37e4e1be-fb82-45a5-8063-6821dcaa5365` | [Preview](https://develnw.mannjal.com/dashboards/37e4e1be-fb82-45a5-8063-6821dcaa5365) |

### Overall Portfolio dashboard

Cards configured:

- Total applications
- Active applications
- Branches represented
- Applications by status
- Applications by completed stage
- Monthly application intake

### Checks & Summary Health dashboard

Cards configured:

- Total checks
- Passed checks
- Failed checks
- Checks by stage
- Failed check titles

The checks dashboard reads persisted configured check JSON, flattens the `all` check items, and reports stage, title, pass, and failure information. It supplements—rather than replaces—the detailed action-summary tables.

### Dashboard validation and execution

All four definitions were passed through `validate_dashboard` before saving. All four saved dashboards were then executed with `execute_dashboard`; every card returned `status: ok`.

Observed saved-dashboard results:

- Overall dashboards: 6/6 cards successful in Dash and develnw.
- Checks dashboards: 5/5 cards successful in Dash and develnw.
- Dash overall metrics: 6 applications, 6 active applications, 1 branch, 2 status rows, 4 completed-stage rows, and 1 monthly-intake row.
- Checks dashboard metrics: 18 total checks, 2 passed, 16 failed; stage and failed-title cards returned data.

### Defect found and corrected

The initial overall-dashboard monthly-intake query returned a text value such as `2026-08`. Dash line charts require ISO date/datetime values, so the card initially failed with:

`field month must contain ISO dates or datetimes`

The query was corrected to return `date_trunc('month', inserted_at)::date`. Both overall dashboards were updated and re-executed successfully afterward.

### Browser preview smoke test

- Dash overall and checks dashboards rendered successfully. Titles, KPI values, charts, refresh controls, export links, and view-data controls were visible.
- develnw backend execution succeeded for both dashboards. Browser preview was not authenticated in the available browser session and redirected to sign-in; this is an access/session limitation, not a dashboard execution error.

### Post-test logs

After dashboard creation, correction, execution, and preview testing:

- Dash low-code error logs: 0.
- develnw low-code error logs: 0.
