/*
 * Mannjal Cover Letter generator ("Enabling Partnership-Led Lending Growth for <Counterparty>").
 *
 * Usage:
 *   node generate_cover_letter.js [config.json] [output.docx]
 *
 * With no config, reproduces the canonical Capital Small Finance Bank cover letter.
 * Pass a JSON config to retarget. Omitted fields fall back to the safe default.
 * See references/config_schema.md and references/regulatory_positioning.md.
 *
 * Requires: npm i -g docx  (and assets/banner.png)
 */
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  ImageRun, Footer, AlignmentType, WidthType, ShadingType, BorderStyle,
  VerticalAlign, PageNumber, LevelFormat
} = require("docx");

const AMBER = "F2B632", DARK = "141414", GREY = "6B6B6B", LIGHT = "F7F7F7", CW = 9360;
const cb = { style: BorderStyle.SINGLE, size: 1, color: "E2E2E2" };
const cellBorders = { top: cb, bottom: cb, left: cb, right: cb };
const M = { top: 25, bottom: 25, left: 100, right: 100 };

const DEFAULT = {
  counterparty: "Capital Small Finance Bank",
  counterpartyType: "bank",          // bank | sfb | nbfc | ucb
  title: "Cover Letter: Enabling Partnership-Led Lending Growth for {CP}",
  salutation: "Dear Sir / Ma'am,",
  intro:
    "Mannjal Technologies Private Limited is pleased to present this proposal to {CP} for enabling scalable, " +
    "technology-led and partnership-driven lending growth across secured products.",
  positioning:
    "Mannjal is a VC-funded lending technology company that supports financial institutions through " +
    "partnership-led asset origination, lending infrastructure, workflow orchestration and portfolio governance " +
    "— working alongside the {ROLE}'s existing systems, credit policies and operating models, rather than replacing them.",
  combines:
    "For {CP}, Mannjal combines two core capabilities: access to a curated partner network for sourcing secured " +
    "lending opportunities, and Dash, Mannjal's technology platform for partner onboarding, workflow, governance " +
    "and monitoring — summarised in full below.",
  capabilities: [
    ["Origination & Partner Network",
      "Access to Mannjal's curated network of 100+ BC partners, originators, fintechs, DSAs and lending " +
      "intermediaries with active borrower pipelines — helping the {ROLE} expand secured lending volumes beyond branch-led sourcing."],
    ["Complementary Technology, Non-Disruptive Model",
      "Dash works alongside the {ROLE}'s existing CBS, LOS/LMS, credit policies, approval hierarchies and " +
      "branch-led processes. No replacement of existing systems; the {ROLE} retains full control over credit " +
      "decisions, disbursement, accounting and customer relationships."],
    ["Governance & Risk Oversight",
      "Structured workflows, maker-checker controls, document validation, approval hierarchies, exception " +
      "management, partner-wise visibility and portfolio monitoring to strengthen credit discipline."],
    ["Compliance & Audit Readiness",
      "End-to-end audit trails, workflow visibility, policy-based approvals, MIS reporting, document repositories " +
      "and reconciliation support, designed to support the {ROLE}'s internal audit and regulatory oversight."],
    ["Future-Ready Infrastructure",
      "Modular architecture built for integration with Account Aggregator, CKYC, credit bureaus, GST/financial " +
      "data, Aadhaar/PAN verification, e-Sign, e-NACH, digital collections and emerging RBI-led digital lending frameworks."],
    ["Orchestration & Operational Excellence",
      "Technical, credit and operational orchestration to improve First-Time-Right processing, reduce turnaround " +
      "times, strengthen partner oversight and improve borrower experience."],
    ["Full-Stack Program Management",
      "Support across the lending lifecycle — partner onboarding, origination management, workflow processing, " +
      "disbursal coordination, reconciliation, partner payouts, collections support, portfolio monitoring, " +
      "reporting and accounting support."],
    ["Outcome-Linked Commercial Model",
      "Pricing aligned to successful business outcomes — commercials linked to incremental lending business, " +
      "disbursements and portfolio growth generated through the platform, rather than large upfront costs."],
  ],
  outcomes: [
    "Sustainable, diversified credit growth across secured segments",
    "Stronger governance, credit process standardisation and portfolio visibility",
    "Enhanced compliance readiness, auditability and operational controls",
    "Reduced operational load on branch, credit and operations teams",
    "A success-linked cost structure tied to actual disbursement growth",
  ],
  nextStepIntro:
    "We would be happy to conduct a focused demo session with {CP}'s business, credit, operations, technology " +
    "and compliance teams, covering:",
  nextSteps: [
    "Mannjal's partner-led lending model and relevant product use cases",
    "Partner onboarding, application intake and credit workflow (BRE, deviations, query management)",
    "Documentation, audit trails, MIS and reconciliation support",
    "A possible pilot structure for {CP}",
  ],
  closing:
    "We look forward to the opportunity to work with {CP} in building a scalable, compliant and " +
    "technology-enabled partnership lending program.",
  disclaimer:
    "This proposal is indicative and non-binding, subject to internal approvals and definitive documentation " +
    "on both sides, and is confidential — intended solely for the named recipient at {CP}.",
};

// Entity-type role noun + capability caveats (regulatory-safe defaults; see references/regulatory_positioning.md)
const ROLE_NOUN = { bank: "Bank", sfb: "Bank", nbfc: "Company", ucb: "Bank" };

function loadConfig(argPath) {
  const cfg = JSON.parse(JSON.stringify(DEFAULT));
  if (argPath && fs.existsSync(argPath)) {
    const user = JSON.parse(fs.readFileSync(argPath, "utf8"));
    Object.assign(cfg, user);
    if (user.capabilities) cfg.capabilities = user.capabilities;
    if (user.outcomes) cfg.outcomes = user.outcomes;
    if (user.nextSteps) cfg.nextSteps = user.nextSteps;
  }
  return cfg;
}

function fill(str, cfg) {
  const role = ROLE_NOUN[cfg.counterpartyType] || "Bank";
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
build(cfg, outPath || "Mannjal_Cover_Letter.docx").then(() => console.log("Written:", outPath));
