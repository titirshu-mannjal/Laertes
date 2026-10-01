---
name: mannjal-pre-demo-note
description: Generate Mannjal's standard pre-demo briefing note for a bank or NBFC before a Dash platform demo. Use this whenever someone on the Mannjal BD/partnerships team needs to prepare, draft, write, or send a pre-demo note, pre-read, or briefing to a prospective lender (bank, small finance bank, or NBFC) ahead of a meeting or platform demo — even if they just paste meeting notes and say "make the pre-demo doc for [Bank]". Produces a 2-page, Mannjal-branded Word file (for internal editing) plus a PDF (to send to the client). Enforces the house rules — client-safe wording, no unconfirmed compliance claims, role-boundary positioning, and a fixed section structure.
---

# Mannjal Pre-Demo Briefing Note

Generates the canonical 2-page pre-demo note Mannjal sends to a bank/NBFC before a Dash demo, so the prospect knows who Mannjal is, what the demo will cover, and what to prepare — and so every BD person produces the same professional, compliance-safe artifact.

The output is **two files**: a **Word** file (the team edits this) and a **PDF** (this is what gets sent to the client). Length is **2 pages, always** — never let it spill to a third.

## When to use

Trigger whenever a Mannjal team member wants to prepare or send anything resembling a pre-demo briefing, pre-read, or intro note to a prospective lender before a meeting/demo — including when they just hand over discovery/meeting notes and ask for "the note for [Bank]". If they paste raw notes, extract the inputs from them first, then follow the workflow below.

## Workflow

1. **Gather the inputs** using the checklist in `references/input_checklist.md`. Pull whatever you can from the conversation or pasted notes; for anything genuinely unknown, use the safe defaults (the script already does this) rather than inventing facts.
2. **Apply the hard rules below** to every line of content you write. These are non-negotiable — they are what makes the note safe to send to a bank.
3. **Write a config JSON** (only the fields you're changing from default — see `references/config_schema.md`) and run the generator:
   ```bash
   cd scripts && npm ls -g docx >/dev/null 2>&1 || npm install -g docx
   node generate_briefing.js /path/to/config.json /mnt/user-data/outputs/Mannjal_Pre-Demo_Briefing_<Bank>.docx
   ```
   With no config it reproduces the canonical Capital Small Finance Bank note (Date/Time/Mode left as fill-in fields).
4. **Convert to PDF** for sending:
   ```bash
   python3 /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf --outdir /mnt/user-data/outputs /mnt/user-data/outputs/Mannjal_Pre-Demo_Briefing_<Bank>.docx
   ```
5. **Verify 2 pages** (`pdfinfo ... | grep Pages`). If it ran to 3, tighten content — never add a page. See "Holding two pages" below.
6. **Present both files** and tell the user which is which (Word = edit, PDF = send), and list any fields still needing their input (Date/Time/Mode, and anything left as a default they should confirm).

## Canonical structure (do not reorder, do not add sections)

Header band (Mannjal logo) → title "Pre-Demo Briefing Note" → subtitle "Partner-Led Lending Platform | Prepared for [Bank]" → session bar (Date / Time / Mode / Duration), then:

1. **Executive snapshot** — 2–3 lines for senior attendees: what Mannjal proposes, the role boundary, and the session's aim.
2. **About Mannjal & role boundary** — what Mannjal does on Dash + the explicit boundary (Bank owns credit/lending/regulatory; Mannjal = enablement/orchestration/tech).
3. **Our understanding of your priorities** — a *confirm/correct* table of discussion areas (shows preparation without presuming).
4. **Demo agenda — what we'll show** — the Dash walkthrough table.
5. **Control, compliance, data & security** — 5 calm bullets (incl. data ownership + no-fund-handling + "specifics in technical review").
6. **Suggested attendees** — 3-row grouped table (Business/Product/Partnership; Credit/Ops; Tech/IT/Compliance/Risk).
7. **Indicative path & timelines** — one line, explicitly non-binding.
8. **Intended outcomes & next steps** — 3 bullets.

Footer (every page): "Mannjal | Indicative and non-binding | Confidential — for the named recipient only | Page N".

(Sections 1–2 above the numbering are the snapshot and header; in the document the numbered headings run 1–7 as in the script.)

## Hard rules (the reason this skill exists)

These encode corrections made by Mannjal leadership. Breaking them produces a note that is unsafe to send.

- **No unconfirmed compliance/architecture claims.** Never state hosting location, data residency, encryption specifics, DPDP compliance, or certifications as fact. Defer them: "can be reviewed with the Bank's Technology / IT / Compliance teams during the technical review." A bank's InfoSec will test any claim made.
- **Never ship bracketed `[confirm]` placeholders to the client.** Either fill a field with confirmed final wording, or use the generic safe wording. Brackets are for internal Word edits only and must be resolved before the PDF goes out. The only acceptable blanks in a sent note are Date/Time/Mode in the session bar.
- **Do not assert "Outsourcing Service Provider" (OSP) unless Mannjal's legal/compliance team has approved that positioning for this counterparty.** For banks, "OSP" maps to RBI's outsourcing framework and invites legal interpretation. Default wording: "subject to the final operating and contractual arrangement agreed with the Bank."
- **Never position Mannjal *as* the LSP.** LSP may appear only as one partnership *model the Bank can choose*, never as Mannjal's own role.
- **Keep the role boundary explicit and twice-stated** (snapshot + Section 2/About): Bank owns credit policy, underwriting, approval, lending decisions, disbursement and regulatory obligations; Mannjal is the enablement/orchestration/technology layer only.
- **Co-lending guardrail.** Wherever co-lending / DA–PTC appears, state that risk-sharing, escrow and blended-rate structures stay bank-side; Mannjal orchestrates workflow, not the risk structure.
- **No fund handling.** The disbursement stage is "disbursement-readiness tracking — no fund handling". Never imply Mannjal touches money.
- **Soften priorities, don't presume them.** Section 3 names discussion areas "as advised by the Bank" — it reflects discovery without claiming to know the Bank's plan. Avoid "our read: you're prioritising X" phrasing in the client copy.
- **Soften the timeline.** Present any pilot timeline as indicative/non-binding and "subject to scope finalisation, Bank review cycles, technical dependencies and contractual closure." Do not commit to a go-live date.
- **Tone:** calm, factual, institutional. Do not over-assert compliance no one asked about — it can invite the scrutiny you're trying to avoid. No marketing superlatives, no "flywheel"/hype language.
- **Confidentiality:** keep the footer line on every page.

## Holding two pages

If it runs long: tighten prose in Sections 1 and the demo footer first; keep tables. Do not shrink the logo, drop the snapshot, or delete the role boundary or the data/no-funds bullets. The defaults already fit; overflow almost always comes from over-long custom bullets — trim those.

## Branding

The logo banner is `assets/banner.png` (white "mannjal" wordmark, amber dot, on black — the script places it full-width at the top). Palette: black `#141414`, amber `#F2B632`, light row fill `#F7F7F7`. The script handles all of this; don't restyle.

## References

- `references/input_checklist.md` — what to gather before generating, and what stays as a safe default if unknown.
- `references/config_schema.md` — the JSON fields the generator accepts (all optional; omitted fields fall back to the canonical defaults).
- `references/example_csfb.md` — the approved Capital Small Finance Bank note as a worked example of correct tone and wording.
