# Regulatory Positioning by Originator Type

This is a **drafting-safety reference**, not legal advice. It exists so the originator-suite
generators never assert a regulatory status or structure that doesn't actually apply to the
originator in front of you. Mismatching this is worse than a style error — it misstates the
counterparty's own legal position in a document that may reach their compliance team.

Set `originatorType` in the config to one of: `nbfc`, `fintech_dsa_bc`. This drives:

1. **The role noun** — "Company" for NBFC, "Partner" for fintech/DSA/BC (used everywhere the
   source docs said "the {ROLE}").
2. **The regulatory anchor paragraph** — which framework is named, and how the relationship is
   described.
3. (fintech/DSA/BC only) **Whether the Digital Lending Directions clause is included** — controlled
   by `isDigitalSourcing`.

## Why this matters (plain-English rationale)

- **NBFC-as-originator** sits inside the RBI Co-Lending Model (Nov 2020 circular) as the
  *originating* institution — it has a real, defined regulatory role: KYC, credit appraisal, and a
  blended-rate share of the loan on its own books. It is legitimate to describe an NBFC counterparty
  using "co-lending," "originating NBFC," and "blended rate," but always **caveat structuring
  details as subject to the NBFC's own board-approved co-lending policy and confirmation with its
  co-lending bank/SFB partner** — Mannjal cannot certify this on the NBFC's behalf, mirroring the
  hedge used for SFB counterparties in the lender suite.

- **Fintechs, DSAs, and BCs generally have no co-lending status at all.** They are governed by RBI's
  outsourcing / Business Correspondent framework, and — where sourcing happens through their own
  digital app or website — the RBI Digital Lending Directions (disclosure, first-loss-default-guarantee,
  and data-handling rules for Lending Service Providers). **Never use "co-lending," "blended rate," or
  "PTC/DA" for this type** — those terms describe a regulatory status this entity does not hold, and
  using them would misrepresent the relationship to the entity's own compliance team.
  - Set `isDigitalSourcing: true` only if the originator sources leads through its own app/website
    (triggers the Digital Lending Directions clause). A pure offline DSA/BC without a digital
    front-end should have `isDigitalSourcing: false`.

## The cross-cutting guardrail: credit-sanctioning power

Regardless of `originatorType`, **never imply the originator (or Mannjal) has credit-sanctioning,
underwriting, or disbursement authority.** For NBFC-as-originator this is nuanced — the NBFC does
retain real credit-appraisal responsibility for its own share of a co-lent loan — but final sanction
and the borrower-facing lending relationship on the acquiring bank's side still sits with the bank.
For fintech/DSA/BC, the line is absolute: sourcing and referral only; sanction, disbursement, and the
lending relationship itself belong solely to Mannjal's partner lender. This is the LSP-overreach risk
regulators and auditors flag most often in digital lending reviews — do not soften it.

## What the generator does with this

The bullet/paragraph text lives in `REGULATORY_ANCHOR` in `scripts/generate_cover_letter.js`. If
Mannjal's legal/compliance team changes the approved wording for a given originator type, update the
string there, not just this file.

## Workflow rule for Claude

1. Before generating, determine which bucket the originator actually falls into — don't guess from
   the name alone. An entity calling itself a "fintech" that actually holds an NBFC licence and
   participates in co-lending is an `nbfc`, not a `fintech_dsa_bc`; check its own site/disclosures
   for licence type (NBFC-ND-SI, NBFC-MFI, etc.) the same way `company_research_checklist.md`
   describes for lender counterparties.
2. Set `originatorType` accordingly, and `isDigitalSourcing` if relevant.
3. Never override the regulatory anchor to strengthen a claim (e.g. implying co-lending status for
   a DSA) unless the person explicitly states the originator's confirmed licence/status — and even
   then, flag that this should get compliance sign-off before sending.
4. If genuinely ambiguous after checking, default to `fintech_dsa_bc` (the more conservative,
   lower-claim bucket) rather than `nbfc`.
