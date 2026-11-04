# Master Mapping Policy

Use the user-provided master mapping scheme as a controlled catalog, not as a bag of code snippets.

Identify the approved catalog by the filename and SHA-256 in [reference-source-index.md](reference-source-index.md). It is an approved source of candidate mapping code, but each expression still requires completeness, prerequisite, type, and scope checks before use. Refer to an entry by file fingerprint plus exact source line until the user supplies stable mapping IDs.

## Register each entry

For every master mapping, record:

| Attribute | Required value |
|---|---|
| Mapping ID | Stable identifier |
| Business meaning | Exact intended meaning |
| Source entity and path | Exact runtime source |
| UDC prerequisite | Capture, calculation, association, UDF, task, or helper required |
| Output type and format | Text, identifier, amount, percentage, boolean, date, list, or other exact type |
| Applicable scope | Global or named clients/products/entities/workflows/versions |
| CAM implementation | Exact approved expression or construction pattern |
| Blank/error behavior | Required behavior for missing or invalid input |
| Approval status | Approved specification or production validated |
| Evidence | Source file, location, version, and confirmation |

## Selection procedure

1. Define the target field's business meaning and destination.
2. Filter master entries by meaning, not label similarity alone.
3. Require exact compatibility of source entity, path, type, prerequisites, and scope.
4. Check the correction ledger and client registry for exceptions.
5. Copy the exact approved expression only when every required attribute matches.
6. Otherwise adapt only the verified shared structure and document the changed portions.

## Creating a new mapping

When no compatible entry exists:

1. Confirm the required business meaning and CAM output format.
2. Locate or design the UDC capture/calculation and runtime storage path.
3. Select only verified helpers and safe-access conventions.
4. Write the candidate expression with explicit entity, list, nil, type, and format behavior.
5. Trace downstream formulas and dependencies.
6. Mark the mapping **Draft**, then run local, cross-file, adversarial, and runtime checks.
7. Add it to the master catalog only after the user confirms that it works correctly and explicitly approves master-level reuse.

Never create a plausible-looking path merely because the CAM destination must be filled.

The approved catalog snapshot has 360 `<%=` starts and 359 closing `%>` delimiters. The fragment beginning at source line 522 is incomplete and must not be copied. Preserve it as source evidence; do not silently repair it or infer the missing operation.

## Cross-client reuse

A production-correct mapping for one client is not automatically a master mapping. Promote it to cross-client use only when the user confirms which parts are shared. Keep lender-specific codes, terminology, defaults, formulas, roles, policy, and routing inside the client namespace.
