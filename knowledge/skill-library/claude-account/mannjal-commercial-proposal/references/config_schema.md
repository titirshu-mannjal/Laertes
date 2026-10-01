# Commercial Proposal — config.json schema

All fields optional except `counterparty` and `counterpartyRole`. Any field omitted renders as a
bracketed placeholder in the output (e.g. `[Amount — to be confirmed]`) — the generator never
guesses or reuses another deal's numbers.

| Field | Type | Notes |
|---|---|---|
| `counterparty` | string | Exact legal name of the entity this proposal is prepared for. |
| `counterpartyRole` | `"lender"` \| `"originator"` | **Required — always confirm with the person, never infer from the name.** `"originator"` is the default if omitted, but don't rely on the default; ask. |
| `program` | string | Program/product line label, e.g. `"Co-Lending Partnership – LAP (Loan Against Property)"`. |
| `product` | string | Free-text product detail paragraph for the Section 2 "Product" row. |
| `partners` | string[] | Names of the counterparty's tentative partners on the other side of the table. |
| `date` | string | Cover page "Date" field. |
| `validUntil` | string | Cover page "Valid Until" field — check this isn't already in the past before generating. |
| `version` | string | Defaults to `"1"` if omitted. |
| `classification` | string | Defaults to `"Confidential"`. |
| `paymentTerms` | string | e.g. `"Invoices shall be payable within 15 days from the invoice date."` |
| `fees.setup` / `fees.setupNature` | string | Platform activation/configuration row. |
| `fees.monthlyMaintenance` / `fees.monthlyNature` | string | Monthly platform fee row. |
| `fees.processingFee` / `fees.processingNature` | string | Processing fee row — nature text should say **who pays whom** explicitly (this was the most common ambiguity in past proposals). |
| `fees.aumFee` / `fees.aumNature` | string | AUM-based fee row — nature text should say **whose book / whose share** the percentage is calculated on. |
| `scopeServices` | `{service, description}[]` | Overrides the default 9-row Scope of Services table. Omit to use the standard Mannjal middleware scope list. |
| `outOfScopeItems` | `{item, condition}[]` | Overrides the default 5-row exclusions table. |

## Role-driven wording (automatic — don't hardcode)

Setting `counterpartyRole` automatically drives, throughout the document:

- Cover subtitle: "Co-Lending Partnership" (originator) vs "Sourcing Partnership" (lender).
- Partner noun: "lending partner(s)" (originator) vs "originator / sourcing partner(s)" (lender).
- Section 2 intro sentence direction (who receives loans sourced by whom).
- Partner Scope clause direction (who is introducing whom to the counterparty).
- "Uniform across ..." wording in Section 3.

Never manually override these in `scopeServices`/`outOfScopeItems` text in a way that contradicts
`counterpartyRole` — check the rendered PDF for consistency before presenting.
