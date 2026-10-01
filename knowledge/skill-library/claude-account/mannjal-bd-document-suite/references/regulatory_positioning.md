# Regulatory Positioning by Counterparty Type

This is a **drafting-safety reference**, not legal advice. It exists so the generators never assert
a partnership structure as available to a counterparty for whom it needs confirmation. When in
doubt, hedge — a bank's legal/compliance team will test every claim in these documents.

Set `counterpartyType` in the config to one of: `bank`, `sfb`, `nbfc`, `ucb`. This drives two things
in both the Cover Letter and Scope of Work generators:

1. **The role noun** — "Bank" for bank/SFB/UCB, "Company" for NBFC (used everywhere the source docs said "the Bank").
2. **The Section 2.2 / partnership-model list** — which structures are named, and how each is hedged.

## Why this matters (plain-English rationale)

- **Scheduled Commercial Banks** are the "acquiring" side of both the RBI Co-Lending Model (Nov 2020
  circular) and Direct Assignment / PTC purchase under the Transfer of Loan Exposures (TLE)
  Directions, 2021. For an SCB counterparty, naming BC, co-lending, DA and securitisation-linked
  workflows as configurable is standard and matches how banks already operate these programs.

- **Small Finance Banks** hold a banking licence, so co-lending and DA/PTC are not categorically
  closed to them — but SFBs carry SFB-specific PSL targets and ANBC computation rules (most
  recently narrowed by the RBI PSL – Targets and Classification (Amendment) Directions, 2026,
  which specifically revised the PSL target and securitisation/co-lending treatment for SFBs), and
  any co-lending or DA/PTC line depends on the individual SFB's own board-approved co-lending
  policy and current PSL/ANBC headroom — something Mannjal cannot certify on the SFB's behalf.
  **Default: name these structures but caveat them as "subject to confirmation" rather than
  presenting them as already available.** This mirrors the wording the Bank's own team approved in
  the canonical Capital Small Finance Bank documents ("DA / PTC portfolio purchase subject to
  confirmation under TLE").

- **NBFCs** sit on the *other* side of these structures — an NBFC is typically the originating /
  sourcing partner in a bank-NBFC co-lending arrangement, not the institution buying PTCs or taking
  DA under TLE. Documents addressed to an NBFC counterparty should describe Mannjal's support for
  the NBFC's own origination, BC/LSP sourcing, and on-lending/assignment of its book to a bank or
  HFC — not frame the NBFC as acquiring pools the way a bank does.

- **UCBs (Urban Co-operative Banks)** follow their own prudential and PSL circulars, distinct from
  SCB/SFB norms. Treat co-lending/DA-PTC as needing confirmation against the UCB-specific framework.

## What the generators do with this

`references/regulatory_positioning.md` (this file) is documentation only — the actual bullet text
lives in `PARTNERSHIP_MODELS` in `scripts/generate_scope_of_work.js` and the role-noun map in both
scripts. If Mannjal's legal/compliance team changes the approved wording for a given entity type,
update the bullet strings there, not just this file.

## Workflow rule for Claude

1. Before generating, determine the counterparty's licence type (see
   `references/company_research_checklist.md`) — don't guess from the name alone (e.g. many
   "X Small Finance Bank" names are self-evident, but confirm NBFC vs HFC vs UCB from the website
   or public RBI registers when unclear).
2. Set `counterpartyType` accordingly in the config passed to both generators.
3. Never override a hedged line to remove the confirmation caveat unless the user explicitly states
   the counterparty's board-approved policy already permits it — and even then, flag that this
   should get a compliance sign-off before sending.
4. If the entity type is genuinely ambiguous after checking the website, default to the most
   conservative hedged wording (treat as `sfb`/`ucb`-style hedging) rather than the open `bank` list.
