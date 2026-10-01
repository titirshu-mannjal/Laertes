# Directive Register

This is the persistent record of **user instructions that are not defects**: house rules, required additions, formatting standards, process preferences, and requirements that earlier work omitted. Read it before every task, alongside the correction ledger and approved patterns.

Keep it separate from the other two records because the evidence bar differs:

| Record | Contents | Promotion requires |
|---|---|---|
| `correction-ledger.md` | Confirmed defects and their root causes | Production execution plus explicit user confirmation |
| `approved-patterns.md` | Reusable production-validated code | Production execution plus explicit user confirmation |
| `directive-register.md` | Instructions on how work should be done | The user stating the instruction and its scope |

A directive is authoritative on statement because it expresses intent rather than asserting that code works. It never promotes a mapping to **Production validated**; a directive tells you what to build, not that what you built is correct.

## Applicability is mandatory

Every entry carries one applicability value. This is the primary defence against carrying one client's rule into another client's configuration:

- **Global** — applies to all clients because it concerns system structure, Dash primitives, or Mannjal working method.
- **Client-only** — applies to the named client, product, configuration version, entity, and workflow only.
- **Session-only** — applies to the current task and must not be reused. Record it, mark it expired at task end, and never carry it forward.

When the user states an instruction without stating scope, **default to Client-only, record it as such, and ask which applicability applies.** Never widen a directive to Global by inference. Volume of use is not evidence of generality: an instruction repeated across three clients stays three Client-only entries until the user confirms it is Global.

## Entry schema

```markdown
## DIR-YYYY-NNN — Short title

- Status: Active | Superseded | Expired
- Applicability: Global | Client-only | Session-only
- Scope: client / product / configuration version / entity / workflow — or "All clients" when Global
- Instructed by: name and role
- Instruction date: YYYY-MM-DD
- Directive: the exact instruction, in the user's terms
- Origin: new requirement | omission the user caught | correction of working-method | formatting or output standard
- Trigger: the conditions under which this directive applies
- Required action: what to do differently, stated as a check or step
- Verification: how to confirm the directive was honoured before delivery
- Known conflicts: directive or ledger IDs this tensions with, or None
- Supersedes / superseded by: directive ID or None
```

## Recording rules

- Append only. Never delete an entry; mark it **Superseded** and link the replacement so the history of the decision survives.
- Record the instruction as given. Do not paraphrase it into something broader, tidier, or more general than the user said.
- When a new directive contradicts an existing directive or ledger entry, surface the conflict, request a decision, and do not act on either until the user resolves it.
- A directive does not override the correction ledger on matters of fact. If the user instructs a pattern that a confirmed ledger entry proves fails at runtime, report the conflict rather than complying.
- Expire every **Session-only** entry at task end.

## Pre-delivery bleed check

Before delivering any client work, list every directive applied and confirm each one is either **Global** or scoped to this exact client, product, version, entity, and workflow. Report any directive applied outside its scope as a defect in your own output, not as a stylistic choice.

## Registered directives

## DIR-2026-001 — Zero-hallucination standard for UDC/CAM work

- Status: Active
- Applicability: Global
- Scope: All clients — Mannjal working method for UDC, CAM, and mapping work
- Instructed by: Titirshu, Mannjal
- Instruction date: 2026-08-11
- Directive: "There is no border for making mistakes." Mannjal is a fintech handling financial data, so UDC/CAM output must be produced "without zero hallucination and with perfect accuracy" — no invented field, label, helper, path, option, or formula, and no error tolerated in a delivered mapping.
- Origin: output standard
- Trigger: Every task in this skill's domain.
- Required action: Cite an exact sheet/cell, UDC line, or master-catalog line for every mapping claim. Where no exact source exists, mark the field **Unsupported** and leave the destination visibly unfilled rather than filling it with a plausible expression. Reconcile labels character-for-character, including spaces, capitalisation, punctuation, and trailing asterisks. Run the adversarial pass from the source artifacts, never from the draft's own reasoning.
- Verification: Before delivery, confirm every mapping in the trace matrix carries an exact source citation and a controlled status, and that nothing is labelled above its evidence.
- Known conflicts: None
- Supersedes / superseded by: None

## DIR-2026-002 — Load this skill and the project references at the start of every project session

- Status: Active
- Applicability: Client-only
- Scope: claude.ai project **Mannjal UDC-CAM Mappings** — all clients whose work is conducted inside that project
- Instructed by: Titirshu, Mannjal
- Instruction date: 2026-08-11
- Directive: Whenever the project is opened, this skill must load automatically and the work must follow it, using the project's `cam11.xlsx`, `UBL_udc.exs`, and `mapping fields.ex` as the reference set.
- Origin: new requirement
- Trigger: Any session attached to the Mannjal UDC-CAM Mappings project.
- Required action: Invoke `build-and-validate-udc-cam-mappings` before answering. Read the project's `claude/PROJECT-PROTOCOL.md`. Retrieve the three reference artifacts with `project_read` and hash-verify the UDC and CAM before any mapping claim. Never ask for a re-upload of an artifact already in the project, and never work from recollection of it.
- Verification: The session's first substantive response states which reference hashes were verified and which checks are **Not tested**.
- Known conflicts: None. Automatic loading depends on the project's custom instructions naming this skill; if the skill was not loaded automatically, say so and load it before proceeding.
- Supersedes / superseded by: None

## DIR-2026-003 — Ardent is structural evidence, never a template to clone

- Status: Active
- Applicability: Global
- Scope: All clients — reuse of any production-correct client configuration as a starting point
- Instructed by: Titirshu, Mannjal
- Instruction date: 2026-08-11
- Directive: Use the Ardent UDC/CAM and the master mapping file as references for understanding how things work and for building a new CAM sheet when asked — not as a file to copy with names swapped.
- Origin: new requirement
- Trigger: Any request to build a new CAM or UDC for another client.
- Required action: Derive from confirmed target-client requirements. Use Ardent only to evidence that a Dash primitive exists and how it is addressed. Replace every client-identifying literal listed in `ardent-reference-structure.md` by explicit decision, and record any unknown target requirement as unresolved rather than inheriting Ardent's behaviour.
- Verification: Run the pre-delivery bleed check and confirm no Ardent label, program name, grade band, policy threshold, or lender-named field survives into another client's output without confirmation.
- Known conflicts: None
- Supersedes / superseded by: None
