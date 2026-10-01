---
name: mannjal-originator-bd-suite
description: Generate Mannjal's three originator-facing BD documents — Cover Letter, Scope of Work, and Pre-Demo Briefing Note — for a prospective sourcing partner (an NBFC acting as co-lending originator, or a fintech/DSA/BC with no lending licence). Use when a Mannjal BD/partnerships person asks to "make the originator pack for [Company]", "cover letter/SOW/pre-demo note for our sourcing partner [Company]", or wants to pitch a fintech/DSA/BC/NBFC-originator on Mannjal's sourcing network — distinct from mannjal-bd-document-suite, which targets banks/SFBs/NBFCs/UCBs as regulated *lending* counterparties. Before generating, asks which document(s) and originator type applies, researches the counterparty's website for legal name and licence status, then applies type-specific regulatory anchoring — co-lending language only for confirmed NBFC originators, outsourcing/BC/Digital-Lending-Directions language for fintech/DSA/BC, never blended — before producing Mannjal-branded Word files and PDFs.
---

# Mannjal Originator BD Suite

Generates all three of Mannjal's canonical BD artifacts for a prospective **sourcing partner** — the
other side of the relationship from `mannjal-bd-document-suite` (which targets regulated lenders:
bank/SFB/NBFC/UCB as the *acquiring* counterparty). All three generators live in this one skill —
there is no separate pre-demo-note skill to hand off to.

1. **Cover Letter** — always **1 page**. "Enabling Partnership-Led Sourcing Growth for
   [Counterparty]." Generator: `scripts/generate_cover_letter.js`.
2. **Scope of Work** — the full Dash Platform Enablement SOW for sourcing partners, ~7 pages, 12
   numbered sections. Generator: `scripts/generate_scope_of_work.js`.
3. **Pre-Demo Briefing Note** — always **2 pages**. Generator: `scripts/generate_briefing.js`.

The non-negotiable design goal, same as the lender suite: **never assert a regulatory status,
structure, or authority the originator doesn't actually hold.** For originators this cuts a
different way than for lenders — the risk isn't overstating Mannjal's compliance infrastructure,
it's overstating the *originator's own* regulatory standing (e.g. implying co-lending status for a
DSA that has none) or implying the originator/Mannjal has credit-sanctioning power it doesn't have.

## When to use

Trigger whenever someone asks for a BD document aimed at a **sourcing partner** — an NBFC acting as
originator in a co-lending arrangement, or a fintech/DSA/BC referring business to a lender — as
opposed to a document aimed at the lending institution itself (use `mannjal-bd-document-suite` for
that).

If it's unclear which side the counterparty is on, ask: is Mannjal pitching this company to *lend*
(use the lender suite) or to *source/refer* business into Mannjal's lender network (use this suite)?
An NBFC can appear on either side depending on the deal — as the lender suite's own regulatory
positioning notes, NBFCs are typically the *originating* side of co-lending, not the acquiring side,
so most NBFC conversations belong here unless the NBFC itself is the one taking the loan onto its
books as an acquiring institution.

## Workflow

### 0. Ask before generating

- **Which document(s)?** Cover Letter / Scope of Work / Pre-Demo Note / the full pack. Only
  generate what's actually needed.
- **Counterparty legal/trade name**, if not already given.
- **Contact name/designation**, if known — otherwise defaults to "Dear Sir / Ma'am,".
- **If a Pre-Demo Note is wanted:** meeting Date / Time / Mode — otherwise these ship as
  `[Date]` / `[Time]` / `[In-person / Video]` placeholders, which is acceptable but worth flagging.
- **Any known priority products, geography, or discovery details** to tailor the capability framing.

Don't re-ask what's already been given earlier in the conversation.

### 1. Minimal-input research (always do this)

Follow `references/company_research_checklist.md`. At minimum, confirm:
- **Exact legal/trade name**
- **Entity type** → maps to `originatorType`: `nbfc` | `fintech_dsa_bc`
- **Digital sourcing channel** (fintech/DSA/BC only) → `isDigitalSourcing`

Tell the person what you found and why — don't silently guess on the regulatory-sensitive field,
even if they already told you a type, since branding can mislead (see the checklist: a "fintech"
brand can sit on top of an NBFC licence).

### 2. Apply regulatory positioning

Read `references/regulatory_positioning.md` before writing any config. It explains why NBFC and
fintech/DSA/BC originators get entirely different regulatory-anchor language — co-lending/blended-rate
framing for a confirmed NBFC originator, outsourcing/BC/Digital-Lending-Directions framing for
fintech/DSA/BC — and why these must never be blended or swapped. This is encoded in the generator
already; you just need to set `originatorType` (and `isDigitalSourcing` where relevant) correctly.

### 3. Generate the documents

```bash
cd scripts && npm ls -g docx >/dev/null 2>&1 || npm install -g docx

# Cover Letter / Scope of Work config (shared fields)
cat > /tmp/originator_config.json << 'EOF'
{ "counterparty": "<Exact Legal Name>", "originatorType": "fintech_dsa_bc", "isDigitalSourcing": true }
EOF
node generate_cover_letter.js /tmp/originator_config.json /mnt/user-data/outputs/Mannjal_Originator_Cover_Letter_<Name>.docx
node generate_scope_of_work.js /tmp/originator_config.json /mnt/user-data/outputs/Mannjal_Originator_Scope_of_Work_<Name>.docx

# Pre-Demo Note config (separate file — same originatorType, plus session-bar fields)
cat > /tmp/originator_predemo_config.json << 'EOF'
{ "counterparty": "<Exact Legal Name>", "originatorType": "fintech_dsa_bc", "isDigitalSourcing": true, "date": "[Date]", "time": "[Time]", "mode": "[In-person / Video]" }
EOF
node generate_briefing.js /tmp/originator_predemo_config.json /mnt/user-data/outputs/Mannjal_Originator_Pre-Demo_Briefing_<Name>.docx
```

With no config path (`""`), each script reproduces the canonical fintech/DSA/BC example. See
`references/config_schema.md` (Cover Letter / SOW) and `references/predemo_config_schema.md`
(Pre-Demo Note) for every field each generator accepts.

Only generate the documents the person actually asked for in step 0.

**Cover Letter length discipline.** Must render as exactly 1 page. If a test render overflows, trim
the capability table to 4–5 rows and outcomes/next-steps to 3–4 bullets via the config overrides
before touching font sizes or margins. Never let it exceed 1 page.

**Pre-Demo Note length discipline.** Must render as exactly 2 pages — never 1, never 3. If content
overflows, tighten prose in the snapshot/about sections first; keep every table and section.

### 4. Convert to PDF and verify

```bash
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Originator_Cover_Letter_<Name>.docx
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Originator_Scope_of_Work_<Name>.docx
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Originator_Pre-Demo_Briefing_<Name>.docx

pdfinfo /mnt/user-data/outputs/Mannjal_Originator_Cover_Letter_<Name>.pdf | grep Pages       # must be 1
pdfinfo /mnt/user-data/outputs/Mannjal_Originator_Pre-Demo_Briefing_<Name>.pdf | grep Pages  # must be 2

pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Originator_Cover_Letter_<Name>.pdf /tmp/ocl_page
pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Originator_Scope_of_Work_<Name>.pdf /tmp/osow_page
pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Originator_Pre-Demo_Briefing_<Name>.pdf /tmp/opd_page
```

Look at the rendered pages before presenting — check the counterparty name, role noun ("Company" vs
"Partner") in *every* document, and that the regulatory anchor / sourcing-models language matches
the confirmed `originatorType` (no co-lending language for a fintech/DSA/BC; no unhedged fintech
language for a genuine NBFC originator). If the Cover Letter is 2 pages or the Pre-Demo Note is 3,
go back to step 3 and trim — don't present an out-of-spec page count.

### 5. Present

Present the Word files (team edits these) and PDFs (send these to the counterparty). Call out:
- The originator type you assumed and why (so they can correct it).
- Whether `isDigitalSourcing` was assumed true/false and why.
- Any field left generic because it wasn't confirmable or wasn't answered in step 0.

## Format fidelity — do not restyle

The generator reproduces the approved layout, section order, and tone of the lender-suite Cover
Letter, adapted for the sourcing side. Don't reorder sections, rename headings, or change the tone.
Customize only: counterparty name/type, contact/salutation, and — only with explicit instruction —
the bullet lists/tables called out as overridable in `config_schema.md`.

## Hard rules

These carry over from the lender suite's approved house style, with originator-specific framing:

- **Role boundary, always explicit.** Mannjal's partner lender retains credit sanction,
  underwriting, disbursement, and all regulatory obligations for the loan. The originator sources
  and refers; it does not sanction or disburse. Mannjal is the technology/workflow layer connecting
  the two — never itself a lender, never holding funds.
- **Regulatory anchor guardrail.** Per `regulatory_positioning.md` — co-lending/blended-rate
  language only for a confirmed NBFC originator; outsourcing/BC/Digital-Lending-Directions language
  for fintech/DSA/BC. Never blend the two, never strengthen a hedge without explicit
  compliance-approved instruction.
- **No fund handling.** Disbursement and payout settlement happen directly between the lending
  partner and the originator — Mannjal never sits in the money flow.
- **No unconfirmed compliance/licence claims.** Don't assert the originator's licence type,
  certifications, or existing lender relationships beyond what's confirmed from research.
- **Never imply credit-sanctioning power** for the originator or for Mannjal, regardless of
  `originatorType`.
- **Role noun consistency.** `originatorType` → "Company" (nbfc) or "Partner" (fintech_dsa_bc),
  applied consistently throughout the document.
- **Never ship bracketed placeholders to the client** other than signature-block fields
  (Name/Designation/Signature/Date).
- **Tone:** calm, factual, institutional. No marketing superlatives or hype language.
- **Confidentiality footer** stays on every page.
- **Page-count discipline:** Cover Letter = 1 page, Pre-Demo Note = 2 pages, always. Trim content
  to fit — never shrink fonts/margins past readability, and never silently ship an out-of-spec
  page count.

## References

- `references/company_research_checklist.md` — what to establish from the web before generating.
- `references/regulatory_positioning.md` — the nbfc vs. fintech_dsa_bc logic behind the regulatory-anchor language, and why it must never be blended.
- `references/config_schema.md` — every field `generate_cover_letter.js` and `generate_scope_of_work.js` accept.
- `references/predemo_config_schema.md` — every field `generate_briefing.js` accepts.

## Branding

Logo banner: `assets/banner.png` (same asset as the lender suite). Palette: black `#141414`, amber
`#F2B632`, light row fill `#F7F7F7`. The script handles all styling — don't restyle by hand.

## Relationship to mannjal-bd-document-suite

This is a sibling skill, not a replacement. Use `mannjal-bd-document-suite` when Mannjal is pitching
a *lending* institution (bank/SFB/NBFC-as-acquirer/UCB); use this skill when Mannjal is pitching a
*sourcing* partner (NBFC-as-originator, fintech, DSA, or BC). The two should never share a
regulatory-anchor paragraph — what's true and safe to say to a lender about compliance
infrastructure is not the same as what's true and safe to say to a sourcing partner about its own
licensing status.
