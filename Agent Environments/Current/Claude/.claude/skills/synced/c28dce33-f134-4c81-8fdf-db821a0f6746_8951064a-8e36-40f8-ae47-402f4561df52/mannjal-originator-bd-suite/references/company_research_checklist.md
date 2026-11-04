# Originator Research Checklist

Before generating, web-search the originator to establish:

1. **Exact legal/trade name** — as it appears on their own website, MCA filings, or LinkedIn
   company page, not an abbreviation the person gave you in chat.
2. **Entity/licence type** → maps to `originatorType`:
   - Holds an NBFC licence (NBFC-ND-SI, NBFC-MFI, NBFC-ICC, etc.) and participates in bank/SFB
     co-lending → `nbfc`.
   - Registered as a fintech, DSA (Direct Selling Agent), or BC (Business Correspondent) with no
     NBFC licence of its own → `fintech_dsa_bc`.
   - **Don't guess from the name.** A company calling itself a "fintech" in its branding may still
     hold an NBFC licence underneath (common pattern: NBFC entity + consumer-facing fintech brand).
     Check "About Us," "Regulatory Disclosures," or RBI's NBFC list if unclear.
3. **Digital sourcing channel** (fintech/DSA/BC only) — does the originator source leads through
   its own app or website, or purely offline (field agents, referrals, physical outlets)? Drives
   `isDigitalSourcing`.
4. **What never to fabricate:**
   - Do not assert a co-lending relationship, blended-rate structure, or PTC/DA status for an
     entity you haven't confirmed holds an NBFC licence.
   - Do not assert a specific existing lending-partner relationship the originator has — only
     Mannjal's own network access.
   - Do not state compliance certifications, data-residency claims, or security certifications
     the originator's own site doesn't confirm.

Tell the person what you found and why ("I'm treating this as a fintech/DSA/BC — no NBFC licence
visible on their site — let me know if that's wrong") before generating, the same way the lender
suite flags its entity-type assumption.
