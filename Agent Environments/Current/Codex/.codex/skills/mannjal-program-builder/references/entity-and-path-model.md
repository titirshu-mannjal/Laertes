# Entity and Path Model

Common current paths are application-level fields and UDF; companies and child company paths; partnership_firms and child paths; sole_proprietorships and child paths; and loan requirement, sanction details, disbursal details, property, invoices, or vehicles only when the selected program supports them.

Confirm the target product schema before using a path. Normalize list/map shapes only for read-only processing unless persistence cardinality is proven. Parent IDs, child keys, and form modules are not interchangeable between entity types.
