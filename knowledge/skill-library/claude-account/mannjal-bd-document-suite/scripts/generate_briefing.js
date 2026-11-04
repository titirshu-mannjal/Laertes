/*
 * Mannjal Pre-Demo Briefing Note generator.
 *
 * Usage:
 *   node generate_briefing.js [config.json] [output.docx]
 *
 * - With no config, produces the canonical Capital Small Finance Bank note
 *   (the "v4" standard) with Date/Time/Mode left as fill-in fields.
 * - Pass a JSON config to retarget to another bank/NBFC. Any field you omit
 *   falls back to the safe default. See references/ for the input checklist
 *   and the rules the content must follow (no unconfirmed claims, etc.).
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

// ---------- defaults (the canonical CSFB v4 content) ----------
const C = JSON.parse(JSON.stringify({
  counterparty: "Capital Small Finance Bank",
  roleNoun: "Bank",
  date: "[Date]", time: "[Time]", mode: "[In-person / Video]", duration: "~60–90 mins",
  snapshot:
    "Mannjal proposes to help {CP} grow partner-led lending across priority products, running the full " +
    "partner-to-disbursement-readiness workflow on its Dash platform. The {ROLE} retains all credit, lending and " +
    "regulatory authority; Mannjal provides partner enablement, workflow orchestration and technology infrastructure, " +
    "subject to the final operating and contractual arrangement agreed with the {ROLE}. This session aims to align on a " +
    "first pilot and next steps.",
  about:
    "Mannjal helps lenders grow through curated lending partners — originators, NBFCs, BC and co-lending partners — " +
    "matched to product, geography, risk appetite and volume, and runs the end-to-end workflow on Dash (application " +
    "intake, documents, queries, approvals, deviations, audit trails, MIS and reconciliation support). {CP} retains " +
    "complete ownership of credit policy, underwriting, approval authority, lending decisions, disbursement and all " +
    "regulatory obligations; Mannjal acts solely as the partner-enablement, workflow-orchestration and technology " +
    "infrastructure layer, subject to the final operating and contractual arrangement agreed with the {ROLE}.",
  prioritiesIntro:
    "To help us prepare, the below outlines initial discussion areas. Please confirm or add, so we can tailor the " +
    "session to the {ROLE}'s priorities.",
  priorities: [
    ["Priority products", "Secured and unsecured priority segments — as advised by the {ROLE}."],
    ["Partnership model", "BC, Co-lending, LSP, Originator-led or DA–PTC — as the {ROLE} prefers."],
    ["Target geography", "As advised by the {ROLE}."],
    ["Monthly volume / ticket size", "As advised by the {ROLE}."],
    ["Starting ingestion", "API / LOS-led and / or CSV–Excel, based on partner readiness — to be confirmed."],
  ],
  demo: [
    ["Partner onboarding & program setup", "Configuring a partner, product program, user roles and workflow stages."],
    ["Application intake", "API / LOS integration, CSV–Excel upload, or FoS / BC interface."],
    ["Documents & eligibility checks", "Completeness, checklist tracking and eligibility aligned to {ROLE} policy."],
    ["Query & approval workflow", "Centralised queries, maker-checker, configurable approval matrix, deviation tracking."],
    ["Disbursement-readiness tracking", "Pending conditions and partner-wise tracking up to disbursement-readiness — no fund handling."],
  ],
  demoFooter:
    "Dash supports API-led / STP journeys, CSV–Excel for non-tech partners, BC / FoS-led sourcing, MSME / CGTMSE " +
    "workflows, and secured lending with legal, technical, valuation, collateral and PDD tracking.",
  controls: [
    "Partner-wise pipeline visibility, case ageing and TAT tracking; configurable approval matrix, deviation and exception tracking.",
    "Centralised query management, document version control, user-wise audit logs, MIS dashboards and reconciliation support.",
    "For co-lending / DA–PTC, risk-sharing, escrow and blended-rate structures remain {ROLE}-side; Mannjal orchestrates workflow, not the risk structure.",
    "Data ownership stays with the {ROLE}: applicant and credit data remains the {ROLE}'s; Mannjal makes no credit decisions and handles no funds (disbursement-readiness only).",
    "Hosting, residency, encryption, access control, DPDP alignment and security documentation can be reviewed with the {ROLE}'s Technology / IT / Compliance teams during the technical review.",
  ],
  attendees: [
    ["Business / Product / Partnership", "Product priority, partner strategy, pilot scope and growth expectations."],
    ["Credit / Operations", "Policy guardrails, approval flow, document process, query handling and TAT fit."],
    ["Technology / IT / Compliance / Risk", "Integration, hosting, access controls, audit trail, data handling and regulatory posture."],
  ],
  timeline:
    "Demo → draft Scope of Work within 24–48 hours → refinement → commercial and technical / security / legal review " +
    "in parallel → contract. A 25–30 day pilot target may be evaluated subject to scope finalisation, {ROLE} review " +
    "cycles, technical dependencies and contractual closure.",
  outcomes: [
    "Confirm priority product segment, target partner type and preferred operating model for a first pilot.",
    "Agree initial pilot geography, ingestion approach and integration / security review requirements.",
    "Move to draft Scope of Work and commercial discussion.",
  ],
}));

// ---------- merge user config ----------
const cfgPath = process.argv[2];
const outPath = process.argv[3] || "Mannjal_Pre-Demo_Briefing.docx";
if (cfgPath && fs.existsSync(cfgPath)) Object.assign(C, JSON.parse(fs.readFileSync(cfgPath, "utf8")));
const CP = C.counterparty;
const ROLE = C.roleNoun || "Bank";
const fill = s => String(s).replace(/\{CP\}/g, CP).replace(/\{ROLE\}/g, ROLE);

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
  children: [new TextRun({ text: "Partner-Led Lending Platform", bold: true, size: 21, font: "Arial", color: AMBER }),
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
      table2(C.priorities, 2900, 6460, ["Topic", "Initial discussion areas — to confirm with the {ROLE}"]),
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
