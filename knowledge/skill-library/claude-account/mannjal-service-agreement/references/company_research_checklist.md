# Company Research Checklist — Service Agreement

Before generating an agreement for a new counterparty, confirm from the
counterparty's own website, MCA (Ministry of Corporate Affairs) filings, or
regulator registries:

1. **Exact legal name** — matches what appears on their own site/letterhead
   and MCA records exactly, including "Limited"/"Private Limited"/"Ltd."
   Use this for both `counterpartyNameUpper` (ALL CAPS) and `counterpartyName`
   (normal case).
2. **Registered office address** — from MCA filing or the counterparty's own
   "Contact Us"/investor-relations page, not a branch or corporate office
   address unless that's what MCA lists as the registered office.
3. **CIN** — cross-check against at least one independent source (MCA,
   Tofler, the counterparty's own regulatory filings/annual report) before
   inserting it. A wrong CIN in an executed contract is a real problem, not
   a cosmetic one.
4. **Entity/licence type** — bank, SFB, NBFC, UCB, or non-lending (fintech/
   DSA/BC). This drives `entityDescription`, `clientBusinessDescription`, and
   the `rbiRegulated` toggle. Don't guess from the brand name alone — a
   "fintech"-branded company can sit on an NBFC licence, and vice versa.
5. **Notice-clause contact** — a legal/compliance email if publicly listed;
   otherwise use a generic placeholder like `[Legal/Compliance email]` and
   flag it for the person to confirm rather than guessing.

Tell the person what you found and flag anything you couldn't independently
verify — same discipline as `mannjal-bd-document-suite`'s research step. Don't
silently guess on the regulatory-sensitive fields even if the person already
gave you an answer.
