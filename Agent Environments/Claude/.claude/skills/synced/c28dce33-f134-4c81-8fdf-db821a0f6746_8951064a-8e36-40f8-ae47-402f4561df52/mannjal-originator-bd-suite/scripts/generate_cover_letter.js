/*
 * Mannjal Originator Cover Letter generator ("Enabling Partnership-Led Sourcing Growth for <Counterparty>").
 *
 * Usage:
 *   node generate_cover_letter.js [config.json] [output.docx]
 *
 * With no config, reproduces the canonical fintech/DSA/BC originator cover letter.
 * Pass a JSON config to retarget. Omitted fields fall back to the safe default.
 * See references/config_schema.md and references/regulatory_positioning.md.
 *
 * Mirrors the structure of the lender-suite generate_cover_letter.js, but the value
 * proposition, regulatory anchor, and role language are flipped for the SOURCING side
 * of the relationship (NBFC-as-originator, or fintech/DSA/BC).
 *
 * Requires: npm i -g docx  (and assets/banner.png)
 */
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  ImageRun, Footer, AlignmentType, WidthType, ShadingType, BorderStyle,
  VerticalAlign, PageNumber,
} = require("docx");

const AMBER = "F2B632", DARK = "141414", GREY = "6B6B6B", LIGHT = "F7F7F7", CW = 9360;
const cb = { style: BorderStyle.SINGLE, size: 1, color: "E2E2E2" };
const cellBorders = { top: cb, bottom: cb, left: cb, right: cb };
const M = { top: 25, bottom: 25, left: 100, right: 100 };

// Entity-type role noun (used everywhere the source text says "the {ROLE}")
const ROLE_NOUN = { nbfc: "Company", fintech_dsa_bc: "Partner" };

// Regulatory anchor sentence — swapped by originatorType. This is the load-bearing
// hedge: never let an nbfc-anchored sentence get used for a fintech/DSA/BC and vice
// versa. See references/regulatory_positioning.md for why.
const REGULATORY_ANCHOR = {
  nbfc:
    "This engagement operates within the RBI Co-Lending Model framework (November 2020 circular), " +
    "with {CP} acting as the originating NBFC. Blended-rate structuring, KYC and credit appraisal " +
    "responsibilities for {CP}'s share of the loan remain with {CP} as originator, subject to {CP}'s " +
    "own board-approved co-lending policy and confirmation with its co-lending bank/SFB partner(s).",
  fintech_dsa_bc:
    "This engagement operates as a sourcing/referral relationship under the RBI outsourcing and Business " +
    "Correspondent framework{DLD_CLAUSE}. {CP} sources and refers borrower applications; credit sanction, " +
    "disbursement and the lending relationship itself remain solely with Mannjal's partner lender, " +
    "never with {CP} or Mannjal.",
};

const DLD_CLAUSE_DIGITAL =
  ", and — where sourcing occurs through {CP}'s own digital app or website — the RBI Digital Lending " +
  "Directions, 2025 (LSP disclosure, first-loan-default-guarantee and data-handling requirements)";

const DEFAULT = {
  counterparty: "Reference Fintech Partners Private Limited",
  originatorType: "fintech_dsa_bc",     // nbfc | fintech_dsa_bc
  isDigitalSourcing: true,              // only used for fintech_dsa_bc; adds the Digital Lending Directions clause
  title: "Cover Letter: Enabling Partnership-Led Sourcing Growth for {CP}",
  salutation: "Dear Sir / Ma'am,",
  intro:
    "Mannjal Technologies Private Limited is pleased to present this proposal to {CP} for enabling " +
    "structured, technology-led access to lending capacity across Mannjal's network of bank and " +
    "Small Finance Bank partners.",
  positioning:
    "Mannjal is a VC-funded lending technology company that connects sourcing partners like {CP} to a " +
    "curated network of lending institutions, and provides Dash, Mannjal's technology platform for " +
    "application intake, workflow, payout tracking and compliance documentation — working alongside " +
    "{CP}'s existing sourcing operations, rather than replacing them.",
  regulatoryAnchor: null, // filled from REGULATORY_ANCHOR[originatorType] unless overridden
  combines:
    "For {CP}, Mannjal combines two core capabilities: structured access to lending partners for faster, " +
    "more consistent disbursal of sourced applications, and Dash, Mannjal's technology platform for " +
    "application intake, tracking, documentation and payout reconciliation — summarised in full below.",
  capabilities: [
    ["Access to Lending Capacity",
      "Structured access to Mannjal's network of bank and Small Finance Bank partners actively seeking " +
      "sourced applications in {CP}'s focus segments and geographies — reducing dependence on any single lender."],
    ["Faster Turnaround, Higher Conversion",
      "Dash routes sourced applications to the lending partner best matched by product, ticket size and " +
      "geography, with structured status tracking to reduce drop-off between sourcing and disbursement."],
    ["Application & Documentation Workflow",
      "Standardised intake forms, document checklists and status tracking so applications reach the " +
      "lending partner First-Time-Right, reducing back-and-forth and rejection rates."],
    ["Payout Visibility & Reconciliation",
      "Transparent, application-level tracking from sourcing through disbursement, with reconciliation " +
      "support for {CP}'s payout claims against the lending partner's records."],
    ["Outcome-Linked Commercial Model",
      "Commercials linked to successfully sourced and disbursed applications, rather than large upfront costs."],
  ],
  outcomes: [
    "Access to a broader, more diversified set of lending partners than a single-lender relationship",
    "Improved application-to-disbursement conversion through structured workflow and tracking",
    "A success-linked cost structure tied to actual disbursement volume",
  ],
  nextStepIntro:
    "We would be happy to conduct a focused demo session with {CP}'s sourcing, operations and " +
    "compliance teams, covering:",
  nextSteps: [
    "Mannjal's partner-lender network relevant to {CP}'s focus products and geographies",
    "Application intake, tracking and documentation workflow on Dash",
    "Payout structure, reconciliation process and reporting",
    "A possible pilot structure for {CP}",
  ],
  closing:
    "We look forward to the opportunity to work with {CP} in building a scalable, compliant and " +
    "technology-enabled sourcing partnership.",
  disclaimer:
    "This proposal is indicative and non-binding, subject to internal approvals and definitive documentation " +
    "on both sides, and is confidential — intended solely for the named recipient at {CP}. Mannjal does not " +
    "hold or handle borrower or partner funds at any stage; disbursement and payout settlement occur " +
    "directly between the lending partner and {CP}.",
};

function loadConfig(argPath) {
  const cfg = JSON.parse(JSON.stringify(DEFAULT));
  if (argPath && fs.existsSync(argPath)) {
    const user = JSON.parse(fs.readFileSync(argPath, "utf8"));
    Object.assign(cfg, user);
    if (user.capabilities) cfg.capabilities = user.capabilities;
    if (user.outcomes) cfg.outcomes = user.outcomes;
    if (user.nextSteps) cfg.nextSteps = user.nextSteps;
  }
  if (!cfg.regulatoryAnchor) {
    const base = REGULATORY_ANCHOR[cfg.originatorType] || REGULATORY_ANCHOR.fintech_dsa_bc;
    cfg.regulatoryAnchor = base.replace(
      /\{DLD_CLAUSE\}/g,
      cfg.originatorType === "fintech_dsa_bc" && cfg.isDigitalSourcing ? DLD_CLAUSE_DIGITAL : ""
    );
  }
  return cfg;
}

function fill(str, cfg) {
  const role = ROLE_NOUN[cfg.originatorType] || "Partner";
  return str.replace(/\{CP\}/g, cfg.counterparty).replace(/\{ROLE\}/g, role);
}

function para(text, opts = {}) {
  const { bold, size, color, spacingAfter = 120, alignment, bullet } = opts;
  return new Paragraph({
    alignment,
    bullet: bullet ? { level: 0 } : undefined,
    spacing: { after: spacingAfter, line: 250 },
    children: [new TextRun({ text, bold, size: size || 21, color: color || DARK, font: "Calibri" })],
  });
}

function heading(text) {
  return new Paragraph({
    spacing: { before: 100, after: 50 },
    children: [new TextRun({ text, bold: true, size: 20, color: DARK, font: "Calibri" })],
  });
}

function capabilityTable(cfg) {
  const headerRow = new TableRow({
    tableHeader: true,
    children: [
      cell("Capability", { bold: true, shade: DARK, color: "FFFFFF", width: 2800 }),
      cell(`What This Means for ${cfg.counterparty}`, { bold: true, shade: DARK, color: "FFFFFF", width: CW - 2800 }),
    ],
  });
  const rows = cfg.capabilities.map((c, i) =>
    new TableRow({
      children: [
        cell(c[0], { bold: true, shade: i % 2 ? LIGHT : "FFFFFF", width: 2800 }),
        cell(fill(c[1], cfg), { shade: i % 2 ? LIGHT : "FFFFFF", width: CW - 2800 }),
      ],
    })
  );
  return new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: [2800, CW - 2800], rows: [headerRow, ...rows] });
}

function cell(text, { bold = false, shade = "FFFFFF", color = DARK, width }) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    shading: { type: ShadingType.CLEAR, fill: shade },
    borders: cellBorders,
    margins: M,
    verticalAlign: VerticalAlign.TOP,
    children: [new Paragraph({ spacing: { line: 230, after: 0 }, children: [new TextRun({ text, bold, size: 17, color, font: "Calibri" })] })],
  });
}

function bulletList(items, cfg) {
  return items.map((t) => para(fill(t, cfg), { size: 18, spacingAfter: 40, bullet: true }));
}

async function build(cfg, outPath) {
  const bannerPath = path.join(__dirname, "..", "assets", "banner.png");
  const bannerImg = fs.existsSync(bannerPath)
    ? new Paragraph({
        alignment: AlignmentType.CENTER,
        spacing: { after: 240 },
        children: [new ImageRun({ data: fs.readFileSync(bannerPath), transformation: { width: 592, height: 39 }, type: "png" })],
      })
    : new Paragraph({ text: "" });

  const children = [
    bannerImg,
    new Paragraph({
      spacing: { after: 140 },
      children: [new TextRun({ text: fill(cfg.title, cfg), bold: true, size: 22, color: DARK, font: "Calibri" })],
    }),
    para(cfg.salutation, { spacingAfter: 90 }),
    para(fill(cfg.intro, cfg), { spacingAfter: 90, size: 19 }),
    para(fill(cfg.positioning, cfg), { spacingAfter: 90, size: 19 }),
    para(fill(cfg.regulatoryAnchor, cfg), { spacingAfter: 90, size: 19 }),
    para(fill(cfg.combines, cfg), { spacingAfter: 110, size: 19 }),
    capabilityTable(cfg),
    heading("EXPECTED OUTCOMES"),
    ...bulletList(cfg.outcomes, cfg),
    heading("SUGGESTED NEXT STEP"),
    para(fill(cfg.nextStepIntro, cfg), { spacingAfter: 70, size: 19 }),
    ...bulletList(cfg.nextSteps, cfg),
    para(fill(cfg.closing, cfg), { spacingAfter: 100, size: 19 }),
    para("Yours Sincerely,", { spacingAfter: 10, size: 19 }),
    para("For Mannjal Technologies Private Limited", { spacingAfter: 10, size: 19 }),
    para("Authorised Signatory", { spacingAfter: 100, size: 19 }),
    new Table({
      width: { size: CW, type: WidthType.DXA },
      columnWidths: [CW],
      rows: [
        new TableRow({
          children: [
            new TableCell({
              width: { size: CW, type: WidthType.DXA },
              shading: { type: ShadingType.CLEAR, fill: LIGHT },
              borders: cellBorders,
              margins: M,
              children: [
                new Paragraph({
                  spacing: { line: 200, after: 0 },
                  children: [
                    new TextRun({
                      italics: true,
                      size: 14,
                      color: GREY,
                      font: "Calibri",
                      text: fill(cfg.disclaimer, cfg),
                    }),
                  ],
                }),
              ],
            }),
          ],
        }),
      ],
    }),
  ];

  const doc = new Document({
    sections: [
      {
        properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 350, bottom: 350, left: 800, right: 800 } } },
        footers: {
          default: new Footer({
            children: [
              new Paragraph({
                alignment: AlignmentType.CENTER,
                children: [
                  new TextRun({ text: "Mannjal Technologies Pvt. Ltd.  |  Confidential  |  Page ", size: 14, color: GREY, font: "Calibri" }),
                  new TextRun({ children: [PageNumber.CURRENT], size: 14, color: GREY, font: "Calibri" }),
                ],
              }),
            ],
          }),
        },
        children,
      },
    ],
  });

  const buf = await Packer.toBuffer(doc);
  fs.writeFileSync(outPath, buf);
}

const [, , cfgPath, outPath] = process.argv;
const cfg = loadConfig(cfgPath);
build(cfg, outPath || "Mannjal_Originator_Cover_Letter.docx").then(() => console.log("Written:", outPath));
