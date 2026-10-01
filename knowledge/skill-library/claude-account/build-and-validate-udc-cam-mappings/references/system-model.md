# UDC–CAM System Model

## Status

This architecture is based on the user's description and inspection of supplied artifacts. It describes the workflow, not approval of any individual mapping in those artifacts.

## Data flow

1. A client-specific Elixir `.exs` UDC configuration is uploaded to Dash.
2. The UDC defines or coordinates forms, tasks, roles, validations, UDF/UDL structures, entity routing, BRE behavior, and exports.
3. Users fill information in Dash; the system records it on application, borrower, entity, associated-record, and UDF structures.
4. A CAM `.xlsx` template contains embedded EEx/Elixir mapping expressions that read those runtime structures.
5. Template evaluation places dashboard data into CAM cells.
6. Excel formulas, lookup sheets, program sheets, scorecards, and working sheets calculate downstream results.
7. The evaluated CAM is downloaded from Dash.

## Validation consequence

A mapping is correct only if the entire chain is correct:

`business meaning → UDC capture/calculation → runtime storage path → CAM EEx expression → cell type/format → Excel dependency → downloaded result`

Valid syntax at one layer does not prove semantic correctness across the chain.

## Known supplied artifacts

- The supplied UDC is a large client configuration and may provide evidence only after task-specific validation.
- The supplied CAM has embedded mapping expressions and spreadsheet calculations.
- The user explicitly stated that the supplied CAM contains errors. Treat it as untrusted and do not learn its mappings wholesale.

## Terminology discipline

Preserve the user's exact organization and partner terminology. Do not expand ambiguous abbreviations such as “BA” without confirmation. Do not assume that generic co-lending conventions override the company's implementation.
