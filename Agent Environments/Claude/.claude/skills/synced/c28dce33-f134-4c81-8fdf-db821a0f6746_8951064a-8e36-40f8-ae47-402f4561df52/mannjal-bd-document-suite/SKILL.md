---
name: mannjal-bd-document-suite
description: Generate Mannjal's three standard BD documents — Cover Letter, Scope of Work, and Pre-Demo Briefing Note — for a prospective bank, Small Finance Bank (SFB), NBFC, or UCB counterparty. Use whenever a Mannjal BD/partnerships team member asks to "make the pack for [Bank]", "generate the cover letter / SOW / pre-demo note for [Company]", or wants any subset of the proposal set for a new lender conversation. Before generating, the skill asks a short round of clarifying questions (which document(s), counterparty legal name/entity type, contact name, meeting details, priority products), researches the counterparty's website to confirm legal name and RBI licence type, then applies entity-specific regulatory positioning (Small Finance Banks and NBFCs get hedged, confirmation-pending wording on co-lending and Direct Assignment/PTC — never asserted as already available) before producing Mannjal-branded Word files (for internal editing) and PDFs (to send to the client) in the exact approved one-skill format.
---

# Mannjal BD Document Suite

Generates all three of Mannjal's canonical BD artifacts for a prospective lending-institution
counterparty. All three generators live in this one skill — there is no separate pre-demo-note
skill to hand off to.

1. **Cover Letter** — always **1 page**. "Enabling Partnership-Led Lending Growth for
   [Counterparty]." Generator: `scripts/generate_cover_letter.js`.
2. **Scope of Work** — the full Dash Platform Enablement SOW, ~8–10 pages, 12 numbered sections.
   Generator: `scripts/generate_scope_of_work.js`.
3. **Pre-Demo Briefing Note** — always **2 pages**. Generator: `scripts/generate_briefing.js`.

All three share one non-negotiable design goal: **never assert a partnership structure, compliance
claim, or regulatory status that hasn't been confirmed for this specific counterparty.** That
discipline is what makes it safe to send these to a bank's legal/compliance team.

## When to use

Trigger whenever someone asks for any one of these documents, or "the pack" / "the proposal set"
for a named bank, SFB, NBFC, or UCB.

## Workflow

### 0. Ask before generating — don't default silently

Before writing any config or running any generator, ask the person (a short batch of questions,
not a long form):

- **Which document(s)?** Cover Letter / Scope of Work / Pre-Demo Note / the full pack. Only
  generate what's actually needed.
- **Counterparty legal name**, if not already given.
- **Contact name/designation**, if known (drives the Cover Letter salutation and, if given, can
  replace "Dear Sir / Ma'am,").
- **If a Pre-Demo Note is wanted:** meeting Date / Time / Mode — otherwise these ship as
  `[Date]` / `[Time]` / `[In-person / Video]` placeholders, which is acceptable but worth flagging.
- **Any known priority products, geography, or discovery details** to tailor Section 2/3 of the
  Pre-Demo Note or the Cover Letter's product framing.

If the person has already supplied an answer earlier in the conversation, don't re-ask it — use
what you have and only ask for what's actually missing. Don't block on questions that have safe
generic defaults (e.g. it's fine to proceed with "Dear Sir / Ma'am," if no contact name exists) —
only ask what materially changes the output.

### 1. Minimal-input research (always do this, even after asking)

Follow `references/company_research_checklist.md`. At minimum, web-search the counterparty to
confirm:
- **Exact legal name**
- **Entity/licence type** → maps to `counterpartyType`: `bank` | `sfb` | `nbfc` | `ucb`

Tell the person what you found ("I'm treating this as an NBFC based on their site — let me know if
that's wrong") — don't silently guess on the regulatory-sensitive field, even if they answered the
question in step 0, since a name alone can be misleading (see the checklist).

### 2. Apply regulatory positioning

Read `references/regulatory_positioning.md` before writing any config. It explains why SFB and
NBFC counterparties get hedged ("subject to confirmation") wording on co-lending and Direct
Assignment/PTC instead of the open wording used for a full scheduled commercial bank, and why NBFC
documents describe the NBFC as the *originating* side of these structures, not the acquiring side.
This is encoded in the generators already — you just need to set `counterpartyType` (Cover
Letter / SOW) and `roleNoun` (Pre-Demo Note — `"Bank"` for bank/sfb/ucb, `"Company"` for nbfc)
correctly and consistently across all three documents.

### 3. Generate the documents

```bash
cd scripts && npm ls -g docx >/dev/null 2>&1 || npm install -g docx

# Cover Letter / Scope of Work config
cat > /tmp/config.json << 'EOF'
{ "counterparty": "<Exact Legal Name>", "counterpartyType": "nbfc" }
EOF
node generate_cover_letter.js /tmp/config.json /mnt/user-data/outputs/Mannjal_Cover_Letter_<Name>.docx
node generate_scope_of_work.js /tmp/config.json /mnt/user-data/outputs/Mannjal_Scope_of_Work_<Name>.docx

# Pre-Demo Note config (separate file — different field set, note roleNoun matches counterpartyType)
cat > /tmp/predemo_config.json << 'EOF'
{ "counterparty": "<Exact Legal Name>", "roleNoun": "Company", "date": "[Date]", "time": "[Time]", "mode": "[In-person / Video]" }
EOF
node generate_briefing.js /tmp/predemo_config.json /mnt/user-data/outputs/Mannjal_Pre-Demo_Briefing_<Name>.docx
```

With no config path (`""`), each script reproduces the canonical Capital Small Finance Bank
document. See `references/config_schema.md` (Cover Letter / SOW) and
`references/predemo_config_schema.md` (Pre-Demo Note) for every field each generator accepts.

Only generate the documents the person actually asked for in step 0.

**Cover Letter length discipline.** The Cover Letter must render as exactly 1 page. The default
8-row capability table plus full bullet lists can overflow to 2 pages depending on counterparty
name length. If a test render overflows, trim content first — cut to 6 capability rows and 3–4
bullets per list via the `capabilities`/`outcomes`/`nextSteps` config overrides (see
`references/config_schema.md`) — before touching font sizes or margins. Never let it exceed 1 page.

**Pre-Demo Note length discipline.** Must render as exactly 2 pages — never 1, never 3. If content
overflows to a third page, tighten prose in Section 1 and the demo footer first (see "Holding two
pages" in `references/predemo_input_checklist.md`); keep every table and section.

### 4. Convert to PDF and verify

```bash
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Cover_Letter_<Name>.docx
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Scope_of_Work_<Name>.docx
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Pre-Demo_Briefing_<Name>.docx

pdfinfo /mnt/user-data/outputs/Mannjal_Cover_Letter_<Name>.pdf | grep Pages        # must be 1
pdfinfo /mnt/user-data/outputs/Mannjal_Pre-Demo_Briefing_<Name>.pdf | grep Pages   # must be 2

pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Cover_Letter_<Name>.pdf /tmp/cl_page
pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Scope_of_Work_<Name>.pdf /tmp/sow_page
pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Pre-Demo_Briefing_<Name>.pdf /tmp/pd_page
```
Look at the rendered pages before presenting — check the counterparty name, role noun ("Bank" vs
"Company") in *every* document including the Pre-Demo Note's table headers, and the
partnership-model hedging all came out right. If the Cover Letter is 2 pages or the Pre-Demo Note
is 3, go back to step 3 and trim — don't present an out-of-spec page count.

### 5. Present

Present the Word files (team edits these) and PDFs (send these to the client). Call out:
- The entity type you assumed and why (so they can correct it).
- Any field left generic because it wasn't confirmable from the website or wasn't answered in step
  0 (e.g. contact name, meeting date/time, specific product focus) — flag these so the person can
  sharpen them.

## Format fidelity — do not restyle

All three generators reproduce the exact approved layout, section order, numbering, and wording of
the canonical Capital Small Finance Bank documents (`references/` in this skill and the uploaded
originals). Don't reorder sections, rename headings, or change the tone. Customize only:
counterparty name/type, contact/salutation, meeting details, and — only with explicit instruction —
the bullet lists/tables called out as overridable in the config-schema references.

## Hard rules (carried over from the approved Mannjal house style)

These apply across all three documents in the suite:

- **Role boundary, always explicit.** The counterparty retains credit policy, underwriting,
  approval authority, lending decisions, disbursement, and all regulatory obligations. Mannjal is
  the technology/workflow-orchestration/middleware layer, plus optional agreed managed servicing.
  Never blur this.
- **Co-lending / DA-PTC guardrail.** Per `regulatory_positioning.md` — name these structures where
  relevant, but hedge them as confirmation-pending for SFB/NBFC/UCB counterparties. Risk-sharing,
  escrow, and blended-rate structures always stay counterparty-side.
- **No unconfirmed compliance/architecture claims.** Hosting location, data residency, encryption
  specifics, DPDP alignment, certifications — never stated as fact. Default: "can be reviewed with
  the [Bank/Company]'s Technology / IT / Compliance teams during the technical review."
- **No fund handling.** Disbursement stage is always "disbursement-readiness tracking — no fund
  handling."
- **Never assert "Outsourcing Service Provider (OSP)" positioning as settled** — the Scope of Work
  already frames managed servicing as an OSP engagement only "where engaged" / "where mutually
  agreed"; don't strengthen that language. The Pre-Demo Note must not assert OSP either unless
  legal/compliance has approved it for this counterparty.
- **Never position Mannjal as the LSP itself** — LSP may appear only as one partnership model the
  counterparty can choose, never as Mannjal's own role.
- **Role noun consistency across all three documents.** `counterpartyType`/`roleNoun` must produce
  the same "Bank" vs "Company" noun everywhere — cover letter, SOW, and pre-demo note (including
  table headers in the pre-demo note, which are templated via `{ROLE}` — don't hardcode "Bank").
- **Never ship bracketed placeholders to the client** other than the acceptable blanks: signature
  block fields (Name/Designation/Signature/Date) and, in the Pre-Demo Note, the Date/Time/Mode
  session-bar fields.
- **Tone:** calm, factual, institutional. No marketing superlatives or hype language.
- **Confidentiality footer** stays on every page of every document.
- **Page-count discipline:** Cover Letter = 1 page, Pre-Demo Note = 2 pages, always. Trim content
  to fit — never shrink fonts/margins past readability, and never silently ship an out-of-spec
  page count.

## References

- `references/company_research_checklist.md` — what to establish from the web before generating, and what never to fabricate.
- `references/regulatory_positioning.md` — the entity-type logic (bank/SFB/NBFC/UCB) behind the co-lending/DA-PTC hedging, and why it exists.
- `references/config_schema.md` — every field `generate_cover_letter.js` and `generate_scope_of_work.js` accept.
- `references/predemo_config_schema.md` — every field `generate_briefing.js` accepts, including `roleNoun`.
- `references/predemo_input_checklist.md` — inputs to gather for the Pre-Demo Note, and how to hold it to 2 pages.
- `references/predemo_example_csfb.md` — the approved Capital Small Finance Bank pre-demo note as a worked example of correct tone and wording.

## Branding

Logo banner: `assets/banner.png` (used in the Cover Letter and Pre-Demo Note headers; the Scope of
Work is text-only per the approved format, matching the uploaded original). Palette: black
`#141414`, amber `#F2B632`, light row fill `#F7F7F7`. Scripts handle all styling — don't restyle by
hand.
