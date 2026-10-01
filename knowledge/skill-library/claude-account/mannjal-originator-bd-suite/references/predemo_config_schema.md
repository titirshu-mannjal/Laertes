# Config Schema — Originator Pre-Demo Briefing Note

`generate_briefing.js` takes an optional JSON config path as the first CLI argument. Omitted fields
fall back to the canonical fintech/DSA/BC defaults baked into the script.

## Fields

| Field | Type | Notes |
|---|---|---|
| `counterparty` | string | Full legal/trade name to print. |
| `originatorType` | `"nbfc"` \| `"fintech_dsa_bc"` | Drives role-noun ("Company"/"Partner") and the Section 4 regulatory control-line hedge. Default `"fintech_dsa_bc"`. |
| `isDigitalSourcing` | boolean | Informational only in this generator (no clause insertion here — see the Cover Letter/SOW generators, which do add the Digital Lending Directions clause). Kept for config consistency across the three generators. |
| `date` / `time` / `mode` / `duration` | string | Session-bar fields. Default to `[Date]` / `[Time]` / `[In-person / Video]` / `~45–60 mins` if not supplied. |
| `snapshot` | string | Executive-snapshot paragraph override. Normally leave as default. |
| `about` | string | Section 1 "About Mannjal & role boundary" override. Normally leave as default. |
| `priorities` | array of `[topic, detail]` | Section 2 table rows. |
| `demo` | array of `[stage, detail]` | Section 3 demo-agenda table rows. |
| `controls` | array of strings | Section 4 bullets. **Index 2 is the regulatory-hedge line** — it is auto-derived from `originatorType` unless `controlsRegLineOverride` is set to a truthy value in config (in which case your `controls[2]` is used verbatim). Only override with explicit compliance-approved wording. |
| `attendees` | array of `[function, why]` | Section 5 table rows. |
| `timeline` | string | Section 6 override. |
| `outcomes` | array of strings | Section 7 bullets. |

## Example — NBFC originator

```json
{
  "counterparty": "Example Microfinance NBFC Limited",
  "originatorType": "nbfc",
  "date": "14 July 2026",
  "time": "3:00 PM IST",
  "mode": "Video"
}
```

## Example — Fintech/DSA/BC originator

```json
{
  "counterparty": "Reference Fintech Partners Private Limited",
  "originatorType": "fintech_dsa_bc",
  "isDigitalSourcing": true
}
```

## Holding it to 2 pages

The default content is tuned to land at exactly 2 pages. If a custom `snapshot`, `about`, or extra
`priorities`/`demo`/`attendees` rows push it to 3 pages, trim prose first — shorten `snapshot` and
`about` before removing table rows, since the tables carry the substantive content the counterparty
needs. Never let it render as 1 page either (that usually means content was accidentally dropped).
