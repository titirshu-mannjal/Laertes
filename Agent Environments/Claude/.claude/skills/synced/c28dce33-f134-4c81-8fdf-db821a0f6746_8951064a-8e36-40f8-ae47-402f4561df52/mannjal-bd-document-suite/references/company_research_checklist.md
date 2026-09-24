# Company Research Checklist

The person triggering this skill may give you almost nothing — often just a company name
("do the pack for XYZ Small Finance Bank"). Before generating any of the three documents, do a
quick web pass to fill the gaps rather than asking the person to supply everything.

## What to establish (in order)

1. **Exact legal name** — as used on the counterparty's own website / regulatory filings (e.g.
   "Capital Small Finance Bank Limited"). Use the full legal name on the Scope of Work cover block
   and signature table; a shorter form is fine in running prose.
2. **Entity/licence type** — this sets `counterpartyType` (see `regulatory_positioning.md`):
   - "Small Finance Bank" in the name or RBI licence category → `sfb`
   - Scheduled commercial bank (private/PSU/foreign bank branch) → `bank`
   - NBFC / NBFC-MFI / HFC (Housing Finance Company, regulated as NBFC by RBI/NHB) → `nbfc`
   - Urban Co-operative Bank → `ucb`
   - If unclear from the website, check the RBI's public list of regulated entities before guessing.
3. **Primary lending products / segments** — secured (MSME, LAP, gold, housing) vs unsecured
   (personal loans, microfinance) — informs the "priority products" framing in the Pre-Demo note
   and any product-specific line in the Cover Letter, if the person wants it customised.
4. **Any existing partner/BC network or digital lending initiative already public** — useful colour
   for the Cover Letter's opening paragraph, but never invent numbers or programs not confirmed by
   the website or the person.
5. **A contact name/designation**, if the person gave one — goes on the addressee line of the Cover
   Letter salutation ("Dear [Name],") if known, otherwise keep "Dear Sir / Ma'am,".

## What NOT to do

- Don't fabricate AUM, branch count, portfolio size, or compliance certifications — if the website
  states them, fine to reference in general terms; otherwise leave generic.
- Don't assert a partnership model (co-lending, DA/PTC) is already confirmed with this counterparty
  just because their website mentions it generally — that only tells you the *category* is relevant
  enough to mention with the standard hedge, not that it's agreed.
- Don't skip the entity-type check even when the name seems obvious — "X Bank" is sometimes an NBFC
  trading under a bank-like name; confirm licence type, not just naming convention.

## Minimal-input flow

If the person gives only a name:
1. Web-search "<name> RBI licence" or "<name> about us" to confirm entity type and legal name.
2. Set sensible defaults for everything else (products = "secured and unsecured priority segments,
   as advised by the Bank/Company" — the existing generic wording already does this).
3. Generate all three documents with that minimal config.
4. Tell the person what you inferred (entity type, legal name) so they can correct it if wrong —
   don't silently guess on the regulatory-sensitive fields without surfacing the assumption.
