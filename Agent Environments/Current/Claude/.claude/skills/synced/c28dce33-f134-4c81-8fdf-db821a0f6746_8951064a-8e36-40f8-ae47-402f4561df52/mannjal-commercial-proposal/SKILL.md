---
name: mannjal-commercial-proposal
description: Generate Mannjal's Commercial Proposal document (cover page, commercial structure, product/partner scope, key terms, scope of services, exclusions, acceptance block) for a prospective counterparty. Use for "make the commercial proposal for [Company]", "draft commercials for [Company]", or any standalone fee/commercials document — as opposed to the full BD pack (Cover Letter/SOW/Pre-Demo Note, which live in mannjal-bd-document-suite / mannjal-originator-bd-suite). Produces two role-aware formats: LENDER side (bank/SFB/NBFC receiving loans sourced by originators Mannjal introduces) vs ORIGINATOR side (NBFC/fintech/DSA/BC sourcing loans placed with lending partners Mannjal introduces). Never guess which side the counterparty is on, never invent product names, fee amounts, or partner names — always ask first, and leave anything unconfirmed as a visible placeholder rather than a guessed value.
---

# Mannjal Commercial Proposal

Generates the standalone Commercial Proposal document — the fee/commercials-focused document
distinct from the 3-document BD pack (Cover Letter, Scope of Work, Pre-Demo Briefing Note) that
`mannjal-bd-document-suite` and `mannjal-originator-bd-suite` produce. Generator:
`scripts/generate_commercial_proposal.js`.

## Why this needs two formats, not one

A commercial proposal names two things that are directional, not symmetric:

- **Who is the counterparty** receiving this specific document.
- **Who is being onboarded/introduced to them** by Mannjal.

If the counterparty is a **lender** (bank/SFB/NBFC/UCB taking loans onto its books), the partners
being onboarded are **originators/sourcing partners**. If the counterparty is an **originator**
(NBFC-as-originator, fintech/DSA/BC sourcing loans), the partners being onboarded are **lending
partners**. Reusing one document's wording for the other side silently reverses who is introducing
whom — e.g. a Partner Scope clause written for an originator ("partners introduced to Orange by
Mannjal" meaning lenders) reads as nonsense, or worse, misleading, if sent to a lender unchanged.

This mirrors the same lender/originator split already encoded in `mannjal-bd-document-suite`
(lender-facing) vs `mannjal-originator-bd-suite` (originator-facing) — see those skills'
`regulatory_positioning.md` references for the underlying regulatory reasoning. This skill applies
the same split to the Commercial Proposal format specifically.

If it's unclear which side the counterparty sits on, ask: is Mannjal proposing commercials to a
company that will **hold the loan on its books** (lender side), or to a company that **sources and
refers business** into a lender's book (originator side)? A single NBFC can be either depending on
the deal — don't infer from the name alone.

## Step 0 — Ask before generating, every time

Do not generate this document from assumptions or by reusing a previous counterparty's filled-in
numbers. Ask a short batch of questions up front (skip any the person already answered earlier in
the conversation):

1. **Which side is the counterparty on?** Lender (receives/holds the loans) or Originator
   (sources/refers the loans)? This sets `counterpartyRole` and changes wording throughout the
   document — get this right before generating anything.
2. **Counterparty legal name.**
3. **Program / product line** (e.g. "Co-Lending Partnership – LAP"). If not yet finalized, leave
   blank — the generator renders a visible placeholder rather than guessing a product.
4. **Tentative partner names** on the other side of the table (the lenders if counterparty is an
   originator; the originators if counterparty is a lender). If not yet confirmed, leave blank.
5. **Commercial terms** — setup fee, monthly platform fee, processing fee, AUM-based fee, and
   payment terms, each with amount AND the "nature" wording (who pays whom, on what base). If any
   of these aren't finalized yet, say so explicitly rather than copying numbers from a different
   counterparty's deal — fee terms are commercially sensitive and deal-specific.
6. **Date / Valid Until / Version**, if known — otherwise these ship as placeholders.

**Never silently reuse another counterparty's product, partner, or fee details.** Every one of
these fields is deal-specific. If the person hasn't confirmed a field, leave it as the generator's
default placeholder (e.g. `[Amount — to be confirmed]`) — a visibly incomplete proposal is far
safer than one that looks complete but contains someone else's terms wearing a new company name.

## Step 1 — Build the config

```json
{
  "counterparty": "Exact Legal Name",
  "counterpartyRole": "lender",
  "program": "Co-Lending Partnership – LAP (Loan Against Property)",
  "partners": ["Partner A", "Partner B"],
  "date": "July 2026",
  "validUntil": "31 August 2026",
  "version": "1",
  "fees": {
    "setup": "Nil",
    "setupNature": "No one-time setup fee. ...",
    "monthlyMaintenance": "INR 25,000 / month",
    "monthlyNature": "Fixed monthly charge ...",
    "processingFee": "0.50% of successfully disbursed loan amount",
    "processingNature": "Payable by [Counterparty] to Mannjal on each successful disbursal ...",
    "aumFee": "0.15% p.a. of AUM (0.0125% / month)",
    "aumNature": "Calculated monthly on month-end principal outstanding under ..."
  },
  "paymentTerms": "Invoices shall be payable within 15 days from the invoice date."
}
```

Leave any field out entirely to render its placeholder — do not fill fields with values you
haven't confirmed with the person. See `references/config_schema.md` for every field, including
the optional `scopeServices` / `outOfScopeItems` overrides (defaults are the standard Mannjal
middleware scope list and cover most engagements as-is).

## Step 2 — Generate

```bash
cd scripts && npm ls docx >/dev/null 2>&1 || npm install docx
node generate_commercial_proposal.js /tmp/config.json /mnt/user-data/outputs/Mannjal_Commercial_Proposal_<Name>.docx
```

## Step 3 — Convert to PDF and verify

```bash
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Commercial_Proposal_<Name>.docx
pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Commercial_Proposal_<Name>.pdf /tmp/cp_page
```

Look at the rendered pages before presenting. Specifically check:
- The role wording is consistent throughout ("co-lending partner" vs "originator/sourcing
  partner", "Co-Lending Partnership" vs "Sourcing Partnership" on the cover subtitle) — a mixed
  document (half lender wording, half originator wording) is worse than an all-placeholder one.
- Every placeholder still in the document is one the person actually left unconfirmed — call these
  out explicitly when presenting so they get filled before sending to the counterparty.
- Table rows don't split across a page break (the generator sets `cantSplit` on every row already
  — if a custom override table doesn't render this way, check that the row was built through the
  same table helpers).

## Step 4 — Present

Present the Word file. Call out:
- Which role (`lender` / `originator`) you generated for, and why — so it's easy to catch if
  guessed wrong.
- Every placeholder still present, listed explicitly, so the person knows exactly what to fill in
  before this goes to the counterparty.

## Format fidelity

Reuses Mannjal's approved Commercial Proposal layout: cover page → Commercial Structure Overview →
Product and Partner Scope → Key Commercial Terms → Scope of Services → Items Outside Base Scope →
Acceptance block. Don't reorder sections or change the visual style (navy headers, Arial body,
alternating row shading) without explicit instruction. The Acceptance section wording is
deliberately non-binding ("Acknowledged and accepted for commercial discussion, subject to
execution of a formal engagement letter or master agreement") — don't strengthen this to sound like
a final signed contract; that's what the separate `mannjal-service-agreement` skill is for.
