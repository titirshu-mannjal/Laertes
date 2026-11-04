# Regulatory Positioning — Service Agreement

This skill generates one contract shell used for **both** sides of Mannjal's
business — a regulated lender (bank/SFB/NBFC/UCB) and a sourcing/originator
partner (NBFC-as-originator, fintech, DSA, or BC). It does this by using the
neutral term **"Client"** throughout instead of "Bank" or "Partner", and by
pushing all role-specific detail into two fields plus the Annexures, rather
than maintaining two separate contracts the way `mannjal-bd-document-suite`
and `mannjal-originator-bd-suite` do for the pitch documents.

This is a deliberate, already-approved design choice (confirmed against the
Capital Small Finance Bank reference document) — don't "fix" it by trying to
reintroduce Bank/Partner role nouns into the Service Agreement.

## The two levers

### 1. `entityDescription`
One clause describing what the counterparty legally is. Keep it factual and
confirmable from the counterparty's own website/MCA filing — this is the same
research discipline as `mannjal-bd-document-suite`'s
`company_research_checklist.md`. Don't assert a licence type you haven't
confirmed.

Examples:
- Bank/SFB: `"a banking company/small finance bank incorporated and existing under applicable laws"`
- NBFC: `"a non-banking financial company registered with the Reserve Bank of India"`
- Fintech/DSA/BC (no lending licence of its own): `"a private limited company incorporated under the Companies Act, 2013, engaged in digital lending facilitation as a Lending Service Provider/DSA"`

### 2. `clientBusinessDescription`
The WHEREAS recital explaining what the counterparty does and why it wants
Dash. This is where lender-side vs. originator-side framing actually lives:

- **Lender-side** (counterparty extends credit itself): keep the default —
  "regulated lending and allied financial services... partnership-led
  lending, originator/partner coordination, lead/referral management..."
- **Originator-side** (counterparty sources/refers only, doesn't sanction or
  disburse): reframe around sourcing/referral, e.g. "sourcing and referring
  prospective borrowers to regulated lending partners... referral
  management, document collection, onboarding support and status tracking."
  Never imply the originator sanctions, disburses, or holds credit risk —
  Annexure I's Scope Limitations already carries this guardrail in fixed
  wording; the recital should not contradict it.

## The `rbiRegulated` toggle

Clauses 8.1/8.3 (audit) and 14.5/14.6 (data localisation) are written with
explicit Reserve Bank of India language in the default template, because the
reference counterparty (Capital Small Finance Bank) is an RBI-licensed SFB.

Leave `rbiRegulated: true` for:
- Banks, SFBs, NBFCs, UCBs (all RBI-regulated).
- NBFC-as-originator or BC/DSA counterparties acting on behalf of an
  RBI-regulated lending partner — RBI's outsourcing/IT directions typically
  flow down through the regulated entity's own contracts, so keeping the
  explicit language is the safer default even here.

Only set `rbiRegulated: false` if you've confirmed with Legal that the
counterparty has no RBI nexus whatsoever (rare — flag this explicitly to the
person requesting the document rather than assuming).

## Hard rules (carried over from the approved Mannjal house style)

- **Role boundary, always explicit.** Annexure I.A (Scope Limitations) is
  fixed wording and must not be edited to grant the Service Provider (or
  imply the Client can delegate to the Service Provider) any credit
  decisioning, sanctioning, disbursement, KYC ownership, or fund-handling
  role. This applies regardless of which side of the deal the Client is on.
- **No unconfirmed compliance/licence claims.** Don't strengthen
  `entityDescription` or `clientBusinessDescription` beyond what's confirmed
  from the counterparty's own site or filings.
- **Never populate Annexure II from another deal's commercial terms.** Always
  leave it as the bracketed placeholder table pending the finalised
  commercial term sheet.
- **Confidentiality footer and Mannjal letterhead stay on every page** — the
  template's header/footer are fixed, don't restyle by hand.
- **Tone:** calm, factual, institutional — matches the rest of the approved
  document; don't add marketing language when filling in fields.
