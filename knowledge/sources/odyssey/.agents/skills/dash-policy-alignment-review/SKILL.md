---
name: dash-policy-alignment-review
description: Compare a Dash programme’s implemented rules with supplied legal or credit-policy authority. Use for BRE, eligibility, underwriting, KYC/KYB, deviation, disclosure, and decision-control reviews; do not use when no authoritative policy is available.
---

# Dash Policy Alignment Review

Review configuration against an identified policy source without inventing legal or credit requirements. Use `$dash-change-impact-tracer` first when the review may result in a configuration change.

Read the root `AGENT.md`, the relevant private OKF product concepts, and the current Odyssey source. The policy document and the current configuration source are the review evidence; the private bundle is context, not policy authority.

## Review method

1. Confirm the programme, policy version/effective date, applicable customer or product segment, and review scope. If the policy or its applicability is unknown, report `insufficient authority` rather than guessing.
2. Map each policy requirement to the implemented field, calculation, check, status, task, approval control, or export. Cite the precise source location for each implementation claim.
3. Use these findings only:
   - `aligned`
   - `potential gap` — source is incomplete or ambiguous
   - `confirmed gap` — policy and implementation demonstrably conflict
   - `policy conflict` — two supplied authorities disagree
   - `insufficient authority`
   - `out of scope`
4. Separate a missing decision control from a missing display. A summary row or badge alone does not prove that a rule gates eligibility, routes a deviation, or prevents stage progression.
5. For every confirmed or potential gap, invoke the impact tracer and list the files that must change versus the files that only require verification.

## Safeguards

- Do not label an agent interpretation as legal approval, credit approval, or human verification.
- Do not change a threshold, approval authority, exception route, or hard-decline rule without an identified policy authority and explicit user direction.
- Do not store policy contents, customer data, or sensitive source responses in the repository or private OKF bundle. Capture only durable, non-sensitive rule provenance and keep agent-authored OKF knowledge `draft`.
- Report source validation, Dash ingestion, and runtime verification separately. Local configuration source is not proof of production behaviour.
