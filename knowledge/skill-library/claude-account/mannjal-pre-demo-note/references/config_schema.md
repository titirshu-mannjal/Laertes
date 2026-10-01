# Config schema

All fields are optional. Omit a field and the generator uses the canonical default. `{CP}` inside any string is replaced with `counterparty`.

```json
{
  "counterparty": "Capital Small Finance Bank",
  "date": "[Date]",
  "time": "[Time]",
  "mode": "[In-person / Video]",
  "duration": "~60–90 mins",

  "snapshot": "2–3 line executive snapshot. Keep role boundary in it.",
  "about": "Section 1 paragraph: what Mannjal does on Dash + explicit role boundary.",

  "prioritiesIntro": "Lead-in line for Section 2.",
  "priorities": [["Topic", "Discussion area — as advised by the Bank."]],

  "demo": [["Stage", "What will be shown."]],
  "demoFooter": "One line on what Dash supports.",

  "controls": ["Bullet 1", "Bullet 2", "..."],
  "attendees": [["Function", "Why useful in the room."]],

  "timeline": "Indicative path; the script prefixes it with an italic 'Indicative and non-binding:'.",
  "outcomes": ["Bullet 1", "Bullet 2", "Bullet 3"]
}
```

## Notes
- `priorities`, `demo`, `attendees` are arrays of `[left, right]` pairs (rendered as 2-column tables).
- `controls` and `outcomes` are arrays of bullet strings.
- Keep `controls` to ~5 bullets and `outcomes` to 3, or the note risks a third page.
- Run: `node generate_briefing.js config.json output.docx`
