# Config Schema — `generate_agreement.py`

Pass a JSON file as the first argument. Any field omitted falls back to the
canonical Capital Small Finance Bank default (the approved reference document
this skill was built from).

| Field | Type | Description | Default |
|---|---|---|---|
| `counterpartyNameUpper` | string | Legal name in ALL CAPS, used in the opening party block. | `CAPITAL SMALL FINANCE BANK LIMITED` |
| `counterpartyName` | string | Legal name in normal case, used in the notice block and signature block. | `Capital Small Finance Bank Limited` |
| `entityDescription` | string | Short clause describing what the counterparty is (entity type + incorporation basis). Drives how a reader understands the counterparty's regulatory footing — see `regulatory_positioning.md`. | `a banking company/small finance bank incorporated and existing under applicable laws` |
| `registeredAddress` | string | Registered office address. Used in the party block and notice block (appears twice). | Midas Corporate Park, 3rd Floor, 37 G.T. Road, Jalandhar, Punjab - 144001, India |
| `cin` | string | Corporate Identification Number. | `L65110PB1999PLC022634` |
| `arbitrationSeat` | string | City/state/country for the arbitration seat and court jurisdiction (Clause 18). Appears twice. | `Bengaluru, Karnataka, India` |
| `clientNoticeEmail` | string | Notice-clause email for the counterparty's legal/compliance contact. | `cs@capitalbank.co.in, or such legal/compliance email as notified by the Client` |
| `clientBusinessDescription` | string | The recital (WHEREAS) sentence describing what the counterparty does and why it's engaging Mannjal. This is the main lever for lender-side vs. originator-side framing — see `regulatory_positioning.md`. | regulated-lending framing (see script) |
| `rbiRegulated` | boolean | `true` keeps the RBI-explicit audit (8.1/8.3) and data-localisation (14.5/14.6) language. `false` swaps in a generic-regulator fallback. Default `true` — flip to `false` only after confirming the counterparty has no RBI nexus at all. | `true` |

## Not yet parameterised (edit `assets/master_template.docx` directly if needed)

- Annexure II fee table — always ships blank with placeholder brackets. Never
  populate this from another counterparty's commercial terms; insert the
  deal-specific commercial term sheet figures by hand after generation.
- Clause numbers, clause text, definitions, and the confidentiality/IP/
  indemnity/liability structure — these are the approved legal wording. Don't
  edit them per-deal; loop in Legal if a specific deal needs different terms.
- Mannjal's own party-block details (CIN, address) — fixed, not a config field.
