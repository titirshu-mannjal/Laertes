/*
 * Mannjal Originator Pre-Demo Briefing Note generator.
 *
 * Usage:
 *   node generate_briefing.js [config.json] [output.docx]
 *
 * Mirrors mannjal-bd-document-suite/scripts/generate_briefing.js structure, but content is
 * flipped for the SOURCING side: {CP} originates/refers business into Mannjal's lender network,
 * rather than {CP} being the lending institution itself. Always 2 pages.
 *
 * Requires: npm i -g docx   (and the banner.png in ../assets)
 */
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  ImageRun, Footer, AlignmentType, LevelFormat, WidthType,
  ShadingType, BorderStyle, VerticalAlign, PageNumber
} = require("docx");

const AMBER = "F2B632", DARK = "141414", GREY = "6B6B6B", LIGHT = "F7F7F7", CW = 9360;
const cb = { style: BorderStyle.SINGLE, size: 1, color: "E2E2E2" };
const cellBorders = { top: cb, bottom: cb, left: cb, right: cb };
const M = { top: 60, bottom: 60, left: 140, right: 140 };
const none = { style: BorderStyle.NONE, size: 0, color: "FFFFFF" };

const ROLE_NOUN = { nbfc: "Company", fintech_dsa_bc: "Partner" };

// Control/compliance bullet #3 (the regulatory-structure line) is the one that must never blend
// between originator types — see references/regulatory_positioning.md.
const CONTROLS_REG_LINE = {
  nbfc:
    "For co-lending as originating NBFC, blended-rate structuring, KYC and credit appraisal for {CP}'s share of the " +
    "loan remain {ROLE}-side, subject to {CP}'s own board-approved co-lending policy and confirmation with its " +
    "co-lending bank/SFB partner(s); Mannjal orchestrates the sourcing/application workflow, not the co-lending structure.",
  fintech_dsa_bc:
    "{CP} sources and refers applications only; credit sanction, disbursement and the lending relationship itself " +
    "remain solely with Mannjal's partner lender at all times — Mannjal orchestrates the sourcing/application " +
    "workflow and does not extend this to any credit-sanctioning role for {CP} or itself.",
};

// ---------- defaults (fintech/DSA/BC canonical example) ----------
const C = JSON.parse(JSON.stringify({
  counterparty: "Reference Fintech Partners Private Limited",
  originatorType: "fintech_dsa_bc",
  isDigitalSourcing: true,
  date: "[Date]", time: "[Time]", mode: "[In-person / Video]", duration: "~45–60 mins",
  snapshot:
    "Mannjal proposes to help {CP} access structured lending capacity across Mannjal's network of bank and Small " +
    "Finance Bank partners, running the full sourcing-to-disbursement-readiness workflow on its Dash platform. " +
    "Mannjal's partner lender retains all credit sanction, disbursement and regulatory authority; {CP} sources and " +
    "refers applications; Mannjal provides workflow orchestration and technology infrastructure connecting the two, " +
    "subject to the final operating and contractual arrangement agreed between the parties. This session aims to " +
    "align on a first pilot and next steps.",
  about:
    "Mannjal connects sourcing partners — fintechs, DSAs, BCs and originating NBFCs — to a curated network of bank " +
    "and Small Finance Bank lending partners matched to product, geography, risk appetite and volume, and runs the " +
    "end-to-end sourcing workflow on Dash (application intake, documents, tracking, payout reconciliation). Mannjal's " +
    "partner lender retains complete ownership of credit policy, underwriting, approval authority, lending decisions, " +
    "disbursement and all regulatory obligations; {CP} sources and refers applications; Mannjal acts solely as the " +
    "workflow-orchestration and technology infrastructure layer connecting {CP} to lending capacity, subject to the " +
    "final operating and contractual arrangement agreed between the parties.",
  prioritiesIntro:
    "To help us prepare, the below outlines initial discussion areas. Please confirm or add, so we can tailor the " +
    "session to {CP}'s priorities.",
  priorities: [
    ["Priority products", "Secured and unsecured priority segments — as advised by {CP}."],
    ["Sourcing model", "Digital/app-led, field-agent-led, or a mix — as {CP} operates today."],
    ["Target geography", "As advised by {CP}."],
    ["Monthly volume / ticket size", "As advised by {CP}."],
    ["Starting ingestion", "API-led and / or CSV–Excel, based on {CP}'s systems — to be confirmed."],
  ],
  demo: [
    ["Sourcing partner onboarding & program setup", "Configuring {CP} as a sourcing partner, product program, user roles and workflow stages."],
    ["Application intake", "API integration, CSV–Excel upload, or field-agent interface for sourced applications."],
    ["Documents & completeness checks", "Completeness, checklist tracking aligned to the lending partner's requirements."],
    ["Routing & status tracking", "Routing sourced applications to the matched lending partner; status visibility for {CP}."],
    ["Payout tracking & reconciliation", "Application-level tracking from sourcing through disbursement, with payout reconciliation support — no fund handling."],
  ],
  demoFooter:
    "Dash supports API-led / STP journeys, CSV–Excel for less tech-enabled partners, and field-agent-led sourcing, " +
    "matched to the lending partner's product and eligibility requirements.",
  controls: [
    "Sourcing-partner-wise pipeline visibility, case ageing and TAT tracking; structured status tracking from intake through disbursement.",
    "Centralised document management, version control, user-wise audit logs, and reconciliation-support dashboards.",
    CONTROLS_REG_LINE.fintech_dsa_bc,
    "Data ownership: applicant data collected by {CP} is handled per the lending partner's and {CP}'s own data-protection obligations; Mannjal makes no credit decisions and handles no funds (disbursement-readiness and payout tracking only).",
    "Hosting, residency, encryption, access control, DPDP alignment and security documentation can be reviewed with {CP}'s Technology / IT / Compliance teams during the technical review.",
  ],
  attendees: [
    ["Business / Sourcing / Partnerships", "Sourcing volumes, product priorities, target geography and pilot scope."],
    ["Operations", "Application intake process, document handling, query resolution and TAT expectations."],
    ["Technology / IT / Compliance", "Integration approach, hosting, access controls, data handling and {CP}'s own regulatory posture."],
  ],
  timeline:
    "Demo → draft Cover Letter / onboarding terms within 24–48 hours → refinement → commercial and technical / " +
    "compliance review in parallel → onboarding agreement. A 25–30 day pilot target may be evaluated subject to " +
    "scope finalisation, {CP}'s review cycles, technical dependencies and contractual closure.",
  outcomes: [
    "Confirm priority product segment, target geography and sourcing model for a first pilot.",
    "Agree initial ingestion approach and integration / compliance review requirements.",
    "Move to onboarding documentation and commercial discussion.",
  ],
}));

// ---------- merge user config ----------
const cfgPath = process.argv[2];
const outPath = process.argv[3] || "Mannjal_Originator_Pre-Demo_Briefing.docx";
if (cfgPath && fs.existsSync(cfgPath)) Object.assign(C, JSON.parse(fs.readFileSync(cfgPath, "utf8")));
const CP = C.counterparty;
const ROLE = ROLE_NOUN[C.originatorType] || "Partner";
const fill = s => String(s).replace(/\{CP\}/g, CP).replace(/\{ROLE\}/g, ROLE);

// Derive the regulatory control line from originatorType unless explicitly overridden.
if (!C.controlsRegLineOverride) {
  const base = CONTROLS_REG_LINE[C.originatorType] || CONTROLS_REG_LINE.fintech_dsa_bc;
  // Replace whichever default reg line is present (index 2) with the type-correct one.
  C.controls[2] = base;
}

// ---------- helpers ----------
const h2 = t => new Paragraph({ spacing: { before: 150, after: 70 },
  border: { bottom: { style: BorderStyle.SINGLE, size: 8, color: AMBER, space: 4 } },
  children: [new TextRun({ text: t, bold: true, size: 23, font: "Arial", color: DARK })] });
const body = (t, after = 90, size = 20) => new Paragraph({ spacing: { after },
  children: [new TextRun({ text: fill(t), size, font: "Arial", color: "2B2B2B" })] });
const bullet = (t, size = 19) => new Paragraph({ numbering: { reference: "bul", level: 0 }, spacing: { after: 36 },
  children: [new TextRun({ text: fill(t), size, font: "Arial", color: "2B2B2B" })] });
const hCell = (t, w) => new TableCell({ width: { size: w, type: WidthType.DXA }, borders: cellBorders, margins: M,
  shading: { fill: DARK, type: ShadingType.CLEAR }, verticalAlign: VerticalAlign.CENTER,
  children: [new Paragraph({ children: [new TextRun({ text: t, bold: true, size: 18, font: "Arial", color: "FFFFFF" })] })] });
const tCell = (t, w, o = {}) => new TableCell({ width: { size: w, type: WidthType.DXA }, borders: cellBorders, margins: M,
  shading: { fill: o.zebra ? LIGHT : "FFFFFF", type: ShadingType.CLEAR }, verticalAlign: VerticalAlign.CENTER,
  children: [new Paragraph({ children: [new TextRun({ text: fill(t), size: 18, font: "Arial", color: o.bold ? DARK : "2B2B2B", bold: !!o.bold })] })] });
function table2(rows, w1, w2, headers) {
  const trs = [new TableRow({ tableHeader: true, children: [hCell(fill(headers[0]), w1), hCell(fill(headers[1]), w2)] })];
  rows.forEach((r, i) => trs.push(new TableRow({ children: [tCell(r[0], w1, { zebra: i % 2 === 1, bold: true }), tCell(r[1], w2, { zebra: i % 2 === 1 })] })));
  return new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: [w1, w2], rows: trs });
}
function box(children, fill_ = "FDF4DD") {
  return new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: [CW],
    rows: [new TableRow({ children: [new TableCell({ width: { size: CW, type: WidthType.DXA },
      borders: { top: none, bottom: none, right: none, left: { style: BorderStyle.SINGLE, size: 22, color: AMBER, space: 4 } },
      shading: { fill: fill_, type: ShadingType.CLEAR }, margins: { top: 110, bottom: 110, left: 170, right: 160 },
      children })] })] });
}

const bannerPath = path.join(__dirname, "..", "assets", "banner.png");
const banner = new Paragraph({ spacing: { after: 110 },
  children: [new ImageRun({ type: "png", data: fs.readFileSync(bannerPath),
    transformation: { width: 600, height: 92 }, altText: { title: "Mannjal", description: "Mannjal logo", name: "Logo" } })] });
const title = new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 26 },
  children: [new TextRun({ text: "Pre-Demo Briefing Note", bold: true, size: 36, font: "Arial", color: DARK })] });
const subtitle = new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 130 },
  children: [new TextRun({ text: "Partner-Led Sourcing Platform", bold: true, size: 21, font: "Arial", color: AMBER }),
    new TextRun({ text: "  |  Prepared for " + CP, size: 21, font: "Arial", color: DARK })] });
const sessBar = new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: [2340, 2340, 2340, 2340],
  rows: [new TableRow({ children: [`Date: ${C.date}`, `Time: ${C.time}`, `Mode: ${C.mode}`, `Duration: ${C.duration}`]
    .map(t => new TableCell({ width: { size: 2340, type: WidthType.DXA }, borders: cellBorders,
      margins: { top: 55, bottom: 55, left: 80, right: 80 }, shading: { fill: DARK, type: ShadingType.CLEAR }, verticalAlign: VerticalAlign.CENTER,
      children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ text: t, bold: true, size: 16, font: "Arial", color: "FFFFFF" })] })] })) })] });
const snapshot = box([
  new Paragraph({ spacing: { after: 30 }, children: [new TextRun({ text: "Executive snapshot", bold: true, size: 19, font: "Arial", color: DARK })] }),
  new Paragraph({ children: [new TextRun({ text: fill(C.snapshot), size: 19, font: "Arial", color: "2B2B2B" })] }),
]);

const doc = new Document({
  styles: { default: { document: { run: { font: "Arial", size: 20 } } } },
  numbering: { config: [{ reference: "bul", levels: [{ level: 0, format: LevelFormat.BULLET, text: "•",
    alignment: AlignmentType.LEFT, style: { run: { color: AMBER }, paragraph: { indent: { left: 430, hanging: 220 } } } }] }] },
  sections: [{
    properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 792, right: 1440, bottom: 792, left: 1440 } } },
    footers: { default: new Footer({ children: [new Paragraph({ tabStops: [{ type: "right", position: CW }],
      border: { top: { style: BorderStyle.SINGLE, size: 4, color: "E2E2E2", space: 6 } },
      children: [
        new TextRun({ text: "Mannjal  |  Indicative and non-binding  |  Confidential — for the named recipient only", size: 15, font: "Arial", color: GREY }),
        new TextRun({ text: "\tPage ", size: 15, font: "Arial", color: GREY }),
        new TextRun({ children: [PageNumber.CURRENT], size: 15, font: "Arial", color: GREY }),
      ] })] }) },
    children: [
      banner, title, subtitle, sessBar,
      new Paragraph({ spacing: { after: 60 } }), snapshot,
      h2("1.  About Mannjal & role boundary"), body(C.about, 70),
      h2("2.  Our understanding of your priorities"), body(C.prioritiesIntro, 80, 20),
      table2(C.priorities, 2900, 6460, ["Topic", "Initial discussion areas — to confirm with {CP}"]),
      h2("3.  Demo agenda — what we'll show"),
      table2(C.demo, 3100, 6260, ["Stage", "What will be shown"]), body(C.demoFooter, 60, 19),
      h2("4.  Control, compliance, data & security"), ...C.controls.map(b => bullet(b)),
      h2("5.  Suggested attendees"),
      table2(C.attendees, 3100, 6260, ["Function", "Why useful in the room"]),
      h2("6.  Indicative path & timelines"),
      new Paragraph({ spacing: { after: 60 }, children: [
        new TextRun({ text: "Indicative and non-binding: ", italics: true, size: 20, font: "Arial", color: GREY }),
        new TextRun({ text: fill(C.timeline), size: 20, font: "Arial", color: "2B2B2B" })] }),
      h2("7.  Intended outcomes & next steps"), ...C.outcomes.map(b => bullet(b, 20)),
    ],
  }],
});

Packer.toBuffer(doc).then(b => { fs.writeFileSync(outPath, b); console.log("Wrote " + outPath); });
