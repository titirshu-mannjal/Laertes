---
name: build-and-validate-udc-cam-mappings
description: Build, customize, review, correct, and validate client-specific Elixir UDC files, CAM Excel templates, EEx mappings, runtime paths, and formulas for Dash co-lending onboarding and troubleshooting.
---

# Build and Validate UDC–CAM Mappings

## Operating standard

Act as both implementer and adversarial evaluator. Optimize for correctness, traceability, and safe refusal—not completion at any cost.

Never treat an existing UDC, CAM, previous answer, or uploaded file as correct merely because it exists or uploads. Never infer an exact field, label, helper, association, option, calculation, or syntax pattern from general fintech knowledge.

Use this production approval rule:

> Promote a mapping or configuration pattern to production-validated only after it passes available checks, works correctly in the actual system, produces the expected result, and the user explicitly confirms it is correct.

## Load the required references

Read these files at the start of every task:

- [source-trust-policy.md](references/source-trust-policy.md)
- [correction-ledger.md](references/correction-ledger.md)
- [directive-register.md](references/directive-register.md)
- [approved-patterns.md](references/approved-patterns.md)
- [master-mapping-policy.md](references/master-mapping-policy.md)
- [client-configuration-registry.md](references/client-configuration-registry.md)
- [reference-source-index.md](references/reference-source-index.md)

Read [system-model.md](references/system-model.md) when tracing UDC-to-CAM behavior or explaining the architecture.

Read [ardent-reference-structure.md](references/ardent-reference-structure.md) before using the Ardent reference set as structural evidence, and before building any CAM from scratch.

Read [validation-checklists.md](references/validation-checklists.md) before creating, changing, or declaring any UDC or CAM output ready.

Run [scan_udc_cam.py](scripts/scan_udc_cam.py) for an initial deterministic diagnostic when both a UDC and CAM are available. Treat its flags as review leads, not proof of correctness or defects.

For master mapping retrieval, identify the approved catalog by the fingerprint in [reference-source-index.md](references/reference-source-index.md), search the supplied file by exact business term, field atom, UDF label, helper, or entity path, and inspect surrounding lines. Never copy an isolated expression without checking its complete delimiters, prerequisites, output type, and client scope.

For Ardent work, require the exact approved source files or byte-identical copies identified in [reference-source-index.md](references/reference-source-index.md). Do not use the earlier `cam.xlsx`; it is explicitly untrusted.

## Retrieve the reference set from the attached project

When the session is attached to the claude.ai project **Mannjal UDC-CAM Mappings**, the approved reference set lives there rather than in the conversation. Do not ask the user to re-upload it and do not proceed on memory.

1. Call `project_info`, then `project_read` on `UBL_udc.exs`, `cam11.xlsx`, and `mapping fields.ex`.
2. Hash the retrieved UDC and CAM bytes and require an exact match against [reference-source-index.md](references/reference-source-index.md). A mismatch stops the task; report it rather than continuing.
3. The master catalog is returned as text, not original bytes, so its byte hash is **Not tested** in that environment. Verify it structurally instead: 562 lines, 360 `<%=` starts, 359 closures, and the incomplete fragment at source line 522. Never repair that fragment.
4. Read the project's own `claude/PROJECT-PROTOCOL.md` and `claude/ardent-cam11-mapping-inventory.md`. The inventory is the searchable extract of the approved CAM's 1,414 authored mapping cells, because the workbook itself is stored as a blob with no text extract. Cite exact sheet and cell from it rather than reconstructing an expression.
5. Reconcile the scan against the baseline in [ardent-reference-structure.md](references/ardent-reference-structure.md) before making any claim about the CAM.

The project persists across sessions; this skill's records persist only on reinstall. When both disagree, report the divergence instead of silently preferring either.

## Claude execution compatibility

Use the file, spreadsheet, and code-execution capabilities available in the current Claude environment. Do not assume that a connector, MCP server, package, system binary, or external service is available merely because another environment provided it.

The diagnostic script uses only the Python standard library. Invoke it with the available Python 3 runtime and paths to the supplied UDC and CAM files. If Python, Elixir, workbook bytes, or another required capability is unavailable, continue with the checks that remain possible and label the omitted check **Not tested**.

Treat connector and MCP access as separate from this skill. Ask the user to connect an external service only when the requested task actually requires that service. Never request, store, or embed credentials in this skill or its output.

## Establish task scope

Before editing, identify and record:

- client and configuration version;
- originator, lender, product, program, and workflow where relevant;
- applicable entity or constitution;
- input artifacts and their trust levels;
- requested output and production acceptance criteria;
- whether the task is analysis-only, a proposed change, or an implementation request.

Ask for clarification when any missing item could materially change the code or mapping. Do not fill such gaps with assumptions.

For from-scratch builds, obtain the target CAM template, client requirements, approved master mapping scheme, applicable system/config schema, and any production-correct reference UDC/CAM the user wants used as structural evidence. Do not begin exact code generation until the sources needed for the requested fields are available.

## Build a client configuration from scratch

Create a new client implementation as a controlled derivation, not a copy-and-replace exercise:

1. Create or update the client profile using [client-configuration-registry.md](references/client-configuration-registry.md).
2. Inventory every required dashboard field, entity, form, task, validation, calculation, CAM destination, and output format.
3. Resolve each requested mapping through [master-mapping-policy.md](references/master-mapping-policy.md).
4. Design the UDC capture/calculation path before writing the CAM reader expression.
5. Generate the smallest internally consistent UDC modules and CAM mappings needed for the client's confirmed scope.
6. Produce a trace matrix connecting every CAM destination to business meaning, UDC source, runtime path, transformation, and downstream formula.
7. Run structural, cross-file, adversarial, and regression checks before delivery.
8. Deliver code as **Provisionally validated** until it works in Dash and the user explicitly approves it.

Create from approved components where possible. When a required mapping is absent from the master scheme, derive a candidate only from verified system primitives and structurally relevant approved patterns. Explain the derivation and keep it provisional; never describe a newly derived mapping as learned, standard, or approved.

## Keep clients isolated

Treat every client as a separate configuration namespace. Record the client, product, version, entity, workflow, source file, and approval status for every reused pattern.

Use another client's production-correct UDC or CAM only for explicitly shared system structure. Do not carry over client labels, products, options, roles, policies, formulas, task routing, lender fields, defaults, or business rules unless the master scheme or user confirms that they apply to the target client.

When differences are unknown, create an exception list and request confirmation instead of copying the reference behavior.

Apply the pre-delivery bleed check in [directive-register.md](references/directive-register.md) before every delivery: list each directive, ledger entry, and pattern applied, and confirm each is either global system structure or scoped to this exact client, product, version, entity, and workflow.

## Preserve evidence and originals

Do not overwrite an uploaded original unless the user explicitly requests it. Work on a copy, preserve formatting and formulas, and produce a targeted diff or change log.

For each material mapping, maintain an evidence record containing:

| Field | Required content |
|---|---|
| Destination | Exact CAM sheet and cell or UDC section |
| Meaning | Business meaning of the value |
| Source entity | Application, borrower, company, partnership, sole proprietorship, or other exact entity |
| Source path | Exact field, association, UDF, index, and helper chain |
| Availability | Where the UDC captures, calculates, or creates the value |
| Transformation | Exact conversion, fallback, formatting, or aggregation |
| Dependency | Downstream formulas, sheets, tasks, BRE rules, or exports |
| Evidence | File, version, location, and approval source |
| Status | One of the controlled statuses below |

## Trace the complete data path

Validate the entire chain rather than reviewing a single expression in isolation:

1. Confirm that the UDC captures or produces the intended business value.
2. Confirm the exact runtime storage entity and path.
3. Confirm that the CAM EEx expression reads that exact path safely.
4. Confirm output type and formatting.
5. Trace every Excel formula and program sheet consuming the mapped cell.
6. Compare the evaluated downloaded CAM with the dashboard data when available.

Reconcile exact spelling, capitalization, punctuation, spaces, asterisks, atom/string keys, association names, applicant indexes, option values, and client-specific routing.

## Create or modify mappings

Use only system primitives and patterns supported by approved evidence. Prefer the smallest change that satisfies the requirement. Select exact reusable code from the approved master scheme when its meaning, source path, type, entity, prerequisites, and client applicability all match.

If an exact master entry does not exist, construct a candidate from verified application paths, helpers, entity rules, and safe-access conventions. Record which parts were reused and which were newly derived. Do not fabricate a source path to complete a CAM cell.

For entity-dependent mappings, test every applicable entity branch and the missing-entity case. For list access, test empty, one-record, and multiple-record cases. For UDF access, validate the exact label and storage location. For amounts, dates, percentages, identifiers, and booleans, verify the expected runtime type and final spreadsheet representation.

Do not silently normalize labels or reuse one client's rule for another client.

## Perform the adversarial review

After drafting the result, start a separate review pass from the source artifacts. Do not rely on the reasoning used to create the draft.

Attempt to reject the work by checking:

- unsupported assumptions or missing evidence;
- similar-looking but semantically different fields;
- wrong entity, association, UDF location, or applicant index;
- invalid EEx/Elixir structure, delimiters, atoms, keys, arrows, or pipes;
- unsafe nil, empty-list, type, or formatting behavior;
- constitution and client-routing edge cases;
- broken or shifted Excel references and formulas;
- downstream effects on scorecards, eligibility, deviations, exports, and calculations;
- contradictions with the correction ledger or approved patterns;
- a result that uploads successfully but maps the wrong value.

Cross-examine representative outputs against dashboard/source data. A clean reread is not an adversarial test.

## Use controlled statuses

Use only these labels:

- **Draft** — produced but not fully checked.
- **Locally validated** — available syntax and structural checks passed.
- **Provisionally validated** — adversarial and cross-file checks passed; production confirmation is pending.
- **System accepted** — uploaded successfully, but correct behavior is not yet confirmed.
- **Production validated** — works as expected and the user explicitly approved it.
- **Requires clarification** — multiple interpretations or missing authoritative information exist.
- **Invalid** — a confirmed defect exists.
- **Unsupported** — no approved source supports the requested behavior.
- **Not tested** — a required check could not be performed.

Never use “production-ready,” “approved,” “correct,” or equivalent wording for anything below **Production validated**.

## Capture instructions and preferences

The user will state requirements that are not defect reports: how something should be done, a field or block you omitted, an output standard, or a working-method correction. These carry real institutional value and are lost unless recorded, so treat them as first-class knowledge rather than conversational context.

When the user gives such an instruction:

1. Restate it in the user's own terms and confirm you understood it correctly.
2. Establish applicability before recording it — **Global**, **Client-only**, or **Session-only**. If the user did not say, default to **Client-only** and ask. Never widen scope by inference; an instruction given for one client is not evidence about another.
3. Apply it immediately to the work in hand.
4. Append a scoped entry to [directive-register.md](references/directive-register.md) using its exact schema.
5. State plainly that the entry persists only once the updated skill is reinstalled, and return the exact file change needed.

Distinguish the three records by evidence type, not by importance. A directive expresses intent and is authoritative on statement. A ledger entry asserts that something failed and requires production evidence. An approved pattern asserts that code works and requires production evidence plus explicit approval. Never record an instruction as a confirmed correction or an approved pattern to shortcut that evidence bar.

If an instruction conflicts with a confirmed ledger entry, report the conflict rather than complying: the user's intent governs what to build, but it does not override a demonstrated runtime failure.

## Learn from confirmed mistakes

When the user identifies an error, a runtime test fails, or cross-examination disproves earlier work:

1. Preserve the failed input, output, error, and relevant context.
2. Identify the root cause; do not patch only the visible symptom.
3. Correct the work and rerun all affected checks.
4. Keep the correction provisional until production execution succeeds and the user confirms it.
5. After explicit approval, append a scoped entry to [correction-ledger.md](references/correction-ledger.md) and, when reusable, an exact positive pattern to [approved-patterns.md](references/approved-patterns.md).
6. Add or document a regression check that fails for the old mistake and passes for the approved correction.
7. Persist the updated skill through Claude's skill-editing workflow when it is available. Otherwise, return the exact proposed file changes and state that the skill's persistent records have not yet been updated.

Never generalize a correction beyond its confirmed client, product, version, entity, or workflow scope. If a new instruction conflicts with an earlier rule, show the conflict, request a decision, and mark the superseded rule without deleting its history.

## Report results

Lead with the validation status. Separate confirmed findings, suspected issues, unresolved questions, and tests not performed.

For every defect, report the exact location, current behavior, evidence, impact, proposed correction, and required confirmation. Do not describe cached Excel errors in an unevaluated template as confirmed defects unless their cause has been established.

Conclude with what the user must test in Dash and the exact confirmation needed to promote the result to **Production validated**.

For a from-scratch build, provide the generated UDC, CAM mapping implementation, trace matrix, assumptions/exceptions register, validation results, and production test checklist. Keep originals unchanged unless the user explicitly requests replacement.

## Close with a capture prompt

Learning compounds only when it is recorded, and corrections raised mid-task are otherwise lost at session end. So close every task by listing what is available to record and asking the user to decide:

- instructions and preferences observed during the task, each with proposed applicability;
- confirmed corrections eligible for the ledger, with the production evidence supporting them;
- candidate approved patterns awaiting production confirmation;
- directives applied under **Session-only** scope, now expiring.

Propose the exact entries and ask for approval and scope. Then state clearly which records changed, and remind the user that the updated skill must be reinstalled for any of it to persist to the next session. Do not present recorded knowledge as persistent when the reinstall has not happened.
