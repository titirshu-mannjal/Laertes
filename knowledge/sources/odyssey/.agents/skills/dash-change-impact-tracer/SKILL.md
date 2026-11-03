---
name: dash-change-impact-tracer
description: Trace the cross-configuration impact of a proposed Dash programme change before editing source. Use for policy thresholds, field changes, task or stage changes, extraction mappings, and any request where related Odyssey files may also require an update.
---

# Dash Change Impact Tracer

Produce an evidence-backed change map before changing a Dash configuration. This skill routes work; it does not replace the family skill that owns an actual edit.

Read the root `AGENT.md`, the private OKF bundle root index, and the relevant product or environment concepts. Inspect current Odyssey source before relying on the bundle.

## Inputs and outcome

Establish the exact deployment, programme, requested behaviour, and authoritative policy or decision source. A vague request such as “raise the credit score” is not enough to infer a policy value. Treat a supplied target value as a proposed change, not as an approved policy, unless the user identifies the authority.

The required outcome is an impact map containing, for every candidate artifact:

| Artifact | Evidence | Relationship | Disposition | Owning skill |
| --- | --- | --- | --- | --- |
| path and record/family | exact field, threshold, stub, or UI label | direct reader/writer, semantic dependency, or suspected | must change, verify, or unaffected | the configuration-family skill |

State confidence for non-direct links. Do not convert a filename similarity or repeated business wording into a confirmed dependency without source evidence.

## Trace workflow

1. Run `scripts/trace-change-impact.sh` with the programme directory and the requested terms. Use exact current field names, threshold labels, task stubs, stage names, and known policy wording as terms.
2. Read the hits in context. Identify the data path: capture or extraction → application field → calculation/check → summary or decision → task/stage/access/export.
3. Search aliases and semantic companions that the basic script cannot infer. For a CIBIL threshold, this includes `CIBIL`, `CIBIL Score`, `credit_score`, `credit_bureau`, score checks, lender eligibility rows, deviation status, CAM cell mappings, and credit-related task text.
4. Perform a mandatory owning-family sweep:
   - UDC: fields, layouts, stages, task stubs, embedded task actions, and exports.
   - Actions and summaries: calculations, checks, status badges, tables, stage movement, and duplicate rules.
   - Extraction: source cells/templates and destination application fields.
   - RBAC: role permissions, stage keys, and task-action availability.
   - Environment configuration: dashboards, FOS, MetaFlows, cron, and workflows only when source evidence connects them.
5. Classify each affected artifact as `must change`, `verify`, or `unaffected`. A display-only artifact normally needs verification, not a matching policy edit.
6. Route the follow-on work only to the applicable existing skills:
   - UDC or fields: `$dash-udc-authoring`.
   - Stage tasks: `$dash-task-authoring`.
   - Actions or extraction: `$dash-action-authoring`.
   - BRE, checks, or summary output: `$dash-summary-action-authoring`.
   - Roles and task permissions: `$dash-rbac-authoring`.
   - Product workflow, MetaFlow, FOS, cron, dashboard, or event: the matching existing family skill.
   - Legal or credit-policy comparison: `$dash-policy-alignment-review`.
7. After a proposed patch, rerun the trace against the changed terms and inspect the focused diff. Update durable OKF knowledge only when the rule, relationship, or decision is materially changed.

## Automation boundary

The trace and routing are automatic. Run every selected family skill as part of the task plan, but do not run unrelated skills just because they exist. Automatic discovery never authorizes a source, Dash, or policy change; retain the approval and validation requirements of the owning skills.

For a policy-sensitive change, stop after the impact map if the policy source, target threshold, or exception authority is missing. For a review-only request, do not edit source.
