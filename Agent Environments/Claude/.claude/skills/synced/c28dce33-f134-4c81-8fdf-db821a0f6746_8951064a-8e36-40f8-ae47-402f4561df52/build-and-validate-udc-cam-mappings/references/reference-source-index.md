# Reference Source Index

Use this index to recognize exact approved sources without relying on filenames or memory alone. Require the source attachment for exact code extraction.

## Approved source identities

| Artifact | Expected filename | SHA-256 | Authority and scope |
|---|---|---|---|
| Ardent UDC | `UBL_udc(1).exs` | `b32d35effd093b0001a612de560879a83cf6f913bc8bab79f1bf0af68ae1b75b` | Production-validated Ardent UDC; client-specific by default |
| Ardent CAM | `cam11.xlsx` | `13afc22aa6d73f06c9171d7e20679217efcf6944b0399cbcbaed23ed5fdc246e` | Production-validated Ardent CAM; Version 1.2 dated 01-Dec-2025; client-specific by default |
| Master mappings | `mapping fields.ex` | `a91dd58c4f37021937750144f39b802b32459373a8a22814d13ca24beadc051e` | Approved catalog of candidate mappings; validate every selected expression and scope |

The earlier uploaded `cam.xlsx` remains untrusted and is not part of this reference set. The approved UDC bytes match the earlier uploaded UDC, but its trust status is now established through this user-confirmed pair.

## Project-resident copies

The reference set is attached to the claude.ai project **Mannjal UDC-CAM Mappings**. Retrieve it with `project_read` rather than asking for a re-upload.

| Project path | Maps to | Re-verified |
|---|---|---|
| `UBL_udc.exs` | Ardent UDC — byte-identical to `UBL_udc(1).exs`; identity by hash, not filename | 2026-08-11, hash matched |
| `cam11.xlsx` | Ardent CAM — byte-identical | 2026-08-11, hash matched |
| `mapping fields.ex` | Master catalog — returned as text, so byte hash is **Not tested** in that transport | 2026-08-11, structural signature matched |
| `claude/PROJECT-PROTOCOL.md` | Project operating protocol and standing accuracy standard | Written 2026-08-11 |
| `claude/ardent-cam11-mapping-inventory.md` | Searchable verbatim extract of the CAM's 1,414 authored mapping cells | Written 2026-08-11 |

The CAM is stored in the project as a binary blob with no text extract, so project search cannot reach its expressions. Use the inventory doc for retrieval and cite exact sheet and cell; parse the workbook when byte-level evidence is required.

## Deterministic inventory

Recomputed and reconciled 2026-08-11 against the hashes above. See [ardent-reference-structure.md](ardent-reference-structure.md) for the counting reconciliation — in particular why 2,248 cells contain EEx while only 1,414 are authored mappings, and why a raw 8,729 `<f>` elements resolve to 7,176 formula cells. Do not treat either pair as a discrepancy.

- UDC: 21,559 lines.
- CAM: 18 worksheets, 2,248 cells containing EEx, 2,268 complete EEx expressions, and 1,423 unique normalized expressions.
- CAM workbook formulas: 7,176 formula cells. Cached formula error values are template-state observations, not defects by themselves.
- Master catalog: 562 lines, 360 EEx starts, 359 complete expressions, and 335 unique normalized complete expressions.
- Master families include application, applicant/co-applicant, UDF, business, credit, financial, verification, fee, amount, date, address, and entity-access mappings.
- Exact normalized overlap: 27 unique master expressions occur in the approved Ardent CAM. Non-overlap does not imply an error because the CAM contains client-specific and more complex expressions.

## Retrieval protocol

1. Hash the supplied files and match them to this index.
2. For a CAM destination, extract the complete sheet/cell EEx value and trace it into the UDC.
3. Inspect direct and downstream Excel formulas.
4. Search the master catalog by exact business term and source field, then inspect surrounding lines.
5. Reject incomplete fragments, including the expression beginning at master source line 522.
6. Verify exact entity, helper, UDF prerequisite, output format, and target-client scope.
7. Record source filename, hash, sheet/cell or line, and approval state in the trace matrix.

For a new client, use Ardent only as structural evidence. Start a separate client registry entry and require explicit confirmation before transferring any Ardent rule.

## Cross-file cautions

Some CAM `get("...")` labels are not found verbatim in the UDC text. This can occur for core fields, nested structures, or other valid reasons. Do not classify absence from a text search as a defect; trace the runtime path and helper behavior.

The CAM's literal `%` following a closing `%>` is confirmed output formatting in relevant cells. See `CORR-2026-001`.
