---
name: mannjal-service-agreement
description: Generate Mannjal's Service Agreement (Technology Enablement and Referral Workflow Services) — the actual legal contract between Mannjal Technologies Private Limited and a counterparty using the Dash platform. Use for "draft the service agreement for [Company]", "prepare the contract for [Company]", "generate the SA for [Company]" — the legal agreement itself, as opposed to the BD pitch documents (Cover Letter/SOW/Pre-Demo Note), which are handled by mannjal-bd-document-suite and mannjal-originator-bd-suite. Works for both a regulated lending counterparty (bank/SFB/NBFC/UCB) and a sourcing/originator counterparty (NBFC-as-originator, fintech, DSA, or BC) via one contract shell built around the neutral term "Client". Before generating, confirms counterparty legal name, address, CIN and entity type from the counterparty's own site/filings, sets the RBI audit/data-localisation language accordingly, and never reuses another counterparty's commercial terms.
---

# Mannjal Service Agreement

Generates Mannjal's Service Agreement — the actual legal contract, not the BD
pitch documents. This is built from, and must stay faithful to, the version
that went through internal legal review and was approved as client-ready
(the Capital Small Finance Bank reference document embedded as
`assets/master_template.docx`).

## Relationship to the BD document skills

This is a sibling to `mannjal-bd-document-suite` and
`mannjal-originator-bd-suite`, not a replacement or an extension of them.
Those generate the Cover Letter / Scope of Work / Pre-Demo Note used to pitch
a prospective counterparty. This skill generates the Service Agreement itself
— the contract that gets signed once the deal is agreed. Don't conflate the
two; if someone asks for "the pack" or "the proposal," that's the BD suite.
If they ask for "the contract," "the agreement," or "the SA," that's this
skill.

Unlike the BD suite, this skill uses **one contract shell for both sides of
the business** (lender and originator counterparties) rather than two
separate documents. See `references/regulatory_positioning.md` for why, and
for exactly what changes per counterparty type.

## Workflow

### 0. Ask before generating

- **Counterparty legal name**, if not already given.
- **Is this counterparty a regulated lender (bank/SFB/NBFC/UCB) or a
  sourcing/originator partner (NBFC-as-originator/fintech/DSA/BC)?** This
  determines the `clientBusinessDescription` framing — see
  `references/regulatory_positioning.md`.
- Don't re-ask what's already been given earlier in the conversation.

### 1. Minimal-input research (always do this)

Follow `references/company_research_checklist.md`. At minimum confirm:
exact legal name, registered office address, CIN, and entity/licence type.
Tell the person what you found and flag anything unconfirmed — don't
silently guess on the regulatory-sensitive fields.

### 2. Decide the RBI toggle and business-description framing

Read `references/regulatory_positioning.md` before writing any config. Set:
- `entityDescription` and `clientBusinessDescription` per the counterparty
  type (lender vs. originator framing).
- `rbiRegulated` (default `true` — only set `false` after explicit
  confirmation the counterparty has no RBI nexus at all).

### 3. Generate the document

```bash
cd scripts
cat > /tmp/sa_config.json << 'EOF'
{
  "counterpartyNameUpper": "<EXACT LEGAL NAME IN CAPS>",
  "counterpartyName": "<Exact Legal Name>",
  "entityDescription": "<see regulatory_positioning.md for phrasing by entity type>",
  "registeredAddress": "<Registered Office Address>",
  "cin": "<CIN>",
  "arbitrationSeat": "Bengaluru, Karnataka, India",
  "clientNoticeEmail": "<Legal/Compliance email or [Legal/Compliance email] placeholder>",
  "clientBusinessDescription": "<lender-side or originator-side framing — see regulatory_positioning.md>",
  "rbiRegulated": true
}
EOF
python3 generate_agreement.py /tmp/sa_config.json /mnt/user-data/outputs/Mannjal_Service_Agreement_<Name>.docx
```

With no config path (`""`), the script reproduces the canonical Capital Small
Finance Bank agreement. See `references/config_schema.md` for every field.

**Leave Annexure II (Fees) as the bracketed placeholder table.** Never copy
another counterparty's commercial terms into it — that table gets filled in
by hand from the deal-specific commercial term sheet before execution.

**Keep the arbitration seat as `Bengaluru, Karnataka, India`** unless
explicitly told to change it — this is Mannjal's standard seat, not something
to vary per counterparty by default.

### 4. Convert to PDF and verify

```bash
python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Service_Agreement_<Name>.docx
pdftoppm -jpeg -r 100 /mnt/user-data/outputs/Mannjal_Service_Agreement_<Name>.pdf /tmp/sa_page
```

Look at the rendered pages before presenting:
- Counterparty name, address and CIN are correct everywhere they appear
  (party block, notice block, signature block).
- The RBI audit (Clause 8) and data-localisation (Clause 14.5/14.6) language
  matches the `rbiRegulated` decision.
- No leftover `{{TOKEN}}` placeholders anywhere in the document — this means
  a config field was missing or misspelled; check against
  `references/config_schema.md`.
- Annexure II is still the blank placeholder table (unless the person
  explicitly gave you finalised commercial terms to insert).

### 5. Present

Present both the Word file (for further editing/redlining) and the PDF (to
send to the client), and convert with LibreOffice per Step 4. Call out:
- The entity type you assumed and why (so they can correct it).
- Whether `rbiRegulated` was set true/false and why.
- That this is a draft for legal/business review, not a signature-ready
  document, until the Annexure II commercial terms are filled in and Legal
  has signed off — same caveat that applies to every contract this skill
  produces. **Claude is not a lawyer**; recommend actual legal counsel review
  before execution, every time.

## Hard rules

- **Don't edit the approved clause wording.** Clauses 1–21 (Definitions
  through General Conditions) and Annexure I.A (Scope Limitations) are the
  legally reviewed text. Only the fields in `config_schema.md` are meant to
  vary per counterparty. If a deal genuinely needs different substantive
  terms (different liability cap, different termination notice period,
  etc.), that's a Legal-reviewed exception, not a config change — flag it
  explicitly rather than silently editing clause text.
- **Role boundary, always explicit, regardless of counterparty type.** The
  Client retains credit decisioning, sanctioning, disbursement, KYC
  ownership, collections and regulatory compliance. Mannjal is technology
  enablement only. Annexure I.A carries this and must not be softened.
- **Never populate Annexure II from another counterparty's commercial
  terms.** Always ship it as the placeholder table pending the finalised
  term sheet.
- **No unconfirmed compliance/licence claims** in `entityDescription` or
  `clientBusinessDescription` — only what's confirmed from the
  counterparty's own site/filings.
- **Mannjal letterhead and confidentiality footer stay on every page** —
  don't restyle the header/footer by hand.
- **Tone:** calm, factual, institutional — matches the rest of the approved
  document.

## References

- `references/company_research_checklist.md` — what to establish before generating, and what never to fabricate.
- `references/regulatory_positioning.md` — the lender-vs-originator framing logic and the `rbiRegulated` toggle.
- `references/config_schema.md` — every field `generate_agreement.py` accepts.

## Assets

- `assets/master_template.docx` — the approved, legally-reviewed Service
  Agreement with counterparty-specific fields replaced by `{{TOKENS}}`. This
  is the source of truth for clause wording; the generator script only fills
  tokens, it does not rewrite clause text.
- `assets/banner.png` — Mannjal letterhead logo (already embedded in the
  template's header; kept here for reference/consistency with the BD suite
  skills).
