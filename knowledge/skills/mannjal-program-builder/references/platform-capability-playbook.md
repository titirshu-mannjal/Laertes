# Platform Capability and Experience Design Playbook

Use this when designing a new Mannjal program, rethinking an operator journey,
or combining several Dash configuration surfaces. The source is the internal
`Copy of Mannjal Platform_ Tech Stack & Key Capabilities_310826.docx`
(document says updated 21 August 2026), at
`/home/titirshu/Mannjal-Knowledge/sources/system-capabilities/`. Its statements describe
platform capabilities and boundaries. They do not prove that a given feature,
provider, helper, event name, or permission is enabled in the target instance.
Confirm exact syntax and behavior in Dash and with the program owner before
building on them. Keep program policy and credit decisions with the lender or
regulated entity.

## Find the opportunity before choosing the configuration

Walk the case from the perspective of each person who touches it: field user,
operations, originator, credit reviewer, specialist, lender approver, and
post-disbursal owner as applicable. At each handoff ask:

1. What event starts this person's work, and how do they know it happened?
2. Which facts, documents, validation results, prior decisions, and changes
   since the last handoff do they need to see together?
3. What is the next decision or correction, and can they perform it where the
   relevant evidence is shown?
4. What happens when data is missing, a query is raised, a provider is slow,
   an SLA expires, or an approval is rejected?
5. What should be written once and reused, what must be explicitly reviewed,
   and what evidence must be retained for the next actor?

Aim to remove navigation, re-entry, waiting, forgotten follow-up, and
unexplained decisions. Where possible measure the current and proposed time
to the next decision, page hops, repeated fields, unresolved work age, or
handoff errors. Propose two or three options when the user wants innovation:
an immediate in-action improvement, an event/workflow improvement, and a
larger multi-role or multi-instance concept if supported by the process.
Recommend the smallest combination with a visible user benefit. Do not add
features simply because the platform has them.

Use a compact candidate record:

```text
User and pain | trigger | evidence shown | action/decision | persisted result
Next owner | Dash surfaces | prerequisite | failure/retry path | runtime proof
```

An idea may be proposed before all prerequisites are known. Mark the unknown
mechanism as `PROVISIONAL`; do not present it as working or release it until
its target-specific proof passes. Use the normal requirement and traceability
process once an idea is selected for implementation.

## Capability composition map

These are the document's stated possibilities, grouped by the problem they
can solve. The exact route, source path, event, helper, provider, and RBAC
shape must come from target evidence.

| When the user needs... | Candidate surfaces | Internal document |
|---|---|---|
| Fast intake without re-entry | Program UDC, CAM/document ingestion, FoS capture, save-time UDV, action summaries | §§2.1, 2.3a, 2.9 |
| A complete case at handoff | Section-tagged documents, role-specific review action, BRE status, queries, generated files, application ZIP | §§2.1–2.2, 2.5, 2.8–2.8a |
| Work that appears at the right moment | Data/stage/query events, role/stage/SLA task, reminders, escalation, dashboard backlog | §§2.5–2.7 |
| A controlled exception decision | BRE signal, recorded deviation, event-created approval task, approver role, linked status, audit trail | §§2.3–2.6, 2.12 |
| Long or asynchronous steps | Product workflow with dependency, pause/resume, approved API or AI step, human review | §§2.10, 3.3 |
| Many cases at once | MetaFlow form/file/API intake, independent record outcomes, correction and reprocessing, run monitoring | §2.10 |
| Several lenders or instances | Permitted cross-instance sharing, lender-fit routing, application copy, lender-specific rules and access | §§2.11, 3.1–3.2 |
| Follow-up after payout | Selected post-disbursal tasks, invoice/repayment record events, over-limit UDV, scheduled monitoring, dashboards | §§2.6–2.7, 3.4 |
| Audit or system migration | Application/instance ledger, scoped ZIP or stage export, generated Word/Excel/PDF, API transfer where configured | §§2.8–2.8a, 2.12, 2.10 |

Keep the mechanisms distinct. UDV blocks invalid saves; BRE evaluates lender
policy; a BRE flag does not itself create an approved deviation. Events react
to changes and can create tasks; product workflows coordinate dependent or
waiting steps; MetaFlows process bulk inputs with per-record outcomes;
scheduled jobs handle time-based work; dashboards show operating state.
When two surfaces overlap, use the one matching the trigger and lifecycle.

## Bigger program concepts to adapt

These are design prompts, not ready-made configurations or permission to
activate a provider. For each, first confirm the relevant records, triggers,
ownership, and runtime path.

### Evidence-first parallel review

After intake and document checks, create separate credit, legal, valuation,
or technical work only for the product's applicable branches. Each reviewer
sees a focused packet of current data and documents and records an outcome.
The lender's handoff action then shows the combined outcomes, unresolved
queries, policy exceptions, and a change summary since originator submission.
Advance only when the configured dependencies and human approvals are met.
Proof: reviewers receive the right task and evidence, rejected or missing
items return to the correct owner, and the final lender view reflects the
latest saved records without re-entry.

### Exception command center

Show BRE results, missing evidence, existing deviation records, approval
status, and the permitted correction or raise action in one task. Saving a
deviation creates one approval task in an accessible stage, with the selected
level and true approver kept separate. Add reminders or a dashboard only if
exceptions have an owner and a meaningful SLA. Proof: pass, incomplete,
deviation, retry, duplicate event, approval, and rejection cases all update
the same application record and visible status. This extends the Gold Loan
in-action summary lesson; its labels and thresholds are not reusable policy.

### Rework loop with no lost context

A lender query or rejected evidence can create an originator correction task
that points to the exact record or document section and preserves the
reviewer's reason. Once corrected, an event returns the case to the same
review owner with the old and new values visible. Proof: no duplicate tasks,
the prior decision remains auditable, and only the authorized actor changes
the source record.

### Bulk intake with a repair queue

A MetaFlow can take a zip, CAMs, CSV or API payload, classify and map files,
then create or update cases independently. Present successes, pending items,
and failures with a concrete reason and a way to retry only the failed
records. An operations dashboard can surface unresolved runs. Proof: mixed
valid/invalid inputs do not lose valid cases, retries do not duplicate them,
and document-to-applicant mapping is checked before users proceed.

### Lender-fit routing with controlled copies

Use captured facts and each lender's configured eligibility checks to show
the originator a best-fit or parallel-submission option. Preview what data
and documents each receiving lender may see; require the authorized
originator action to copy or submit. Each lender then runs its own policy and
decision. Proof: copies retain only permitted data, lender-specific checks
run in the correct program, outcomes remain separate, and audit records the
handoff. Do not let a routing score impersonate a credit approval.

### Async verification with an explicit review stop

A workflow can send a consented KYC, ITR, Udyam, or document extraction
request through the configured provider, pause for a customer or API result,
and place the returned evidence beside the target form for human/checker
review. Low-confidence or mismatched values become a correction task. Proof:
success, timeout, provider failure, duplicate callback, and human rejection
all leave a legible state and allow a controlled retry. Do not silently write
model output into a credit decision.

### Living handoff and archive pack

Generate a lender-specific workbook or document and a scoped application ZIP
at the stage where another team needs them. Include permitted uploaded
documents, queries, decisions, and workflow evidence as appropriate. Show
pack readiness and missing items in the task before download. Proof: render
and reopen the actual output, verify representative field values and file
membership, and test both allowed and denied exports. Use the complete ZIP
only when the recipient needs it; a focused stage pack may be clearer.

### Selective post-disbursal watchlist

For products with agreed post-disbursal duties, derive follow-up work from
repayment, invoice, document-expiry, or time-based signals. Put the account's
current exposure, prior actions, and the next permitted control in the task;
show the backlog in an operations dashboard. Proof: an update creates or
refreshes the right work once, resolution clears the queue, and overdue items
reach the configured owner. Do not imply full loan servicing where only
selected post-disbursal operations exist.

## Boundaries that shape every design

- Each participant has its own instance and role boundaries. Cross-instance
  sharing follows bilateral program permissions; it is not a global pool of
  all application data (§§2.11, 4).
- Credit policy, sanction, deviations, and final decisions belong to the
  lender or regulated entity. AI, routing, and external API results provide
  evidence for review; they do not independently approve credit (§§1, 3.3, 4).
- Regulated integrations require the participating entity's configured
  provider, credentials, consent, schema, and data-use terms (§§2.9–2.10, 4).
- Maker/checker separation must be tested at the user level, not inferred
  from two labels or roles (§§2.4–2.5).
- Audit, retention, and export are program-specific; confirm which data may
  be shown, shared, downloaded, and kept (§§2.12, 4).
- The document describes client-configurable file size and bulk capability.
  Check the target deployment, payload path, and operational limits before
  promising a particular throughput or maximum file size (§§2.1, 2.10).

## Functional proof for a composed experience

Static configuration checks establish shape. A working experience needs an
end-to-end test on a fresh application or controlled MetaFlow run:

1. Cause the real trigger and inspect the created task, workflow step,
   notification, dashboard state, or export link.
2. View it as the intended actor and as one forbidden actor. Confirm that the
   evidence is current, understandable, and sufficient for the next action.
3. Save or decide through the actual UI path. Inspect persisted records and
   the next owner's view, not just source code or an upload response.
4. Repeat with missing data, correction, rejection, retry, duplicate event,
   and an asynchronous failure where those paths exist.
5. For documents, download the generated artifact and compare its contents
   with known application values. For bulk work, verify mixed outcomes and
   per-record retry. For cross-instance work, verify the permitted payload on
   both sides.

Record the exact environment and evidence. Call the idea a proposal until
the target runtime proves it; call an upload `SYSTEM ACCEPTED` only. Reuse
the established Gold Loan, ACPL, and KV SBL lessons for their applicable
mechanics without copying their program policy.
