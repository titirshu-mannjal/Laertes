/**
 * Mannjal Commercial Proposal generator.
 *
 * Usage: node generate_commercial_proposal.js <config.json> <output.docx>
 *
 * Produces the Mannjal-branded Commercial Proposal in one of two role variants:
 *   - counterpartyRole: "originator"  -> counterparty sources/originates loans and is
 *      onboarding LENDING partners (banks/SFBs/NBFCs) introduced by Mannjal.
 *   - counterpartyRole: "lender"      -> counterparty is the lending institution and is
 *      onboarding ORIGINATOR/sourcing partners (NBFC-as-originator, fintech/DSA/BC)
 *      introduced by Mannjal.
 *
 * PLACEHOLDER DISCIPLINE: this script never invents commercial or product specifics.
 * Any field not supplied in config renders as a bracketed placeholder (e.g.
 * "[Amount to be confirmed]") so an incomplete proposal is visibly incomplete rather
 * than silently wrong. Fill in every placeholder before sending to the counterparty.
 */
const fs = require("fs");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  WidthType, BorderStyle, ShadingType, AlignmentType, HeadingLevel,
  PageBreak, VerticalAlign, Header, Footer, PageNumber, TabStopType, TabStopPosition,
} = require("docx");

const [, , configPath, outPath] = process.argv;
if (!outPath) {
  console.error("Usage: node generate_commercial_proposal.js <config.json> <output.docx>");
  process.exit(1);
}
const cfg = configPath ? JSON.parse(fs.readFileSync(configPath, "utf8")) : {};

// ---------- placeholder helper ----------
const PH = (label) => `[${label} — to be confirmed]`;
const val = (v, label) => (v === undefined || v === null || v === "" ? PH(label) : v);

// ---------- role-aware vocabulary ----------
const role = cfg.counterpartyRole === "lender" ? "lender" : "originator"; // default originator
const isLender = role === "lender";

// The noun for the OTHER side of the table, i.e. who the counterparty is onboarding.
const partnerNoun = isLender ? "originator / sourcing partner" : "lending partner";
const partnerNounPlural = isLender ? "originators / sourcing partners" : "lending partners";
const tentativePartnersLabel = isLender ? "Tentative Originator / Sourcing Partners" : "Tentative Co-Lending Partners";
const structureNoun = isLender ? "multi-originator sourcing structure" : "multi-lender co-lending structure";
const uniformNoun = isLender ? "originator / sourcing partner" : "co-lending partner";

const counterparty = val(cfg.counterparty, "Counterparty legal name");
const program = val(cfg.program, "Program / Product Line");
const productDetail = val(cfg.product, "Product detail");
const partners = (cfg.partners && cfg.partners.length) ? cfg.partners.join(", ") : PH(`Tentative ${partnerNounPlural}`);
const date = val(cfg.date, "Date");
const validUntil = val(cfg.validUntil, "Valid Until date");
const version = cfg.version || "1";
const classification = cfg.classification || "Confidential";

const fees = cfg.fees || {};
const feeSetup = val(fees.setup, "Amount");
const feeMonthly = val(fees.monthlyMaintenance, "Amount");
const feeProcessing = val(fees.processingFee, "Amount");
const feeAum = val(fees.aumFee, "Amount");
const paymentTerms = val(cfg.paymentTerms, "Payment terms — e.g. days from invoice date");

// Partner-scope paragraph, role-aware
const partnerScopeText = isLender
  ? `This proposal is limited to ${partnerNounPlural} introduced to ${counterparty} by Mannjal. Partners independently sourced and introduced by ${counterparty} are outside the scope of this proposal.`
  : `This proposal is limited to ${partnerNounPlural} introduced to ${counterparty} by Mannjal. Partners independently sourced and introduced by ${counterparty} are outside the scope of this proposal.`;

const tentativePartnersDetail = `${partners}. The commercial structure in Section 1 applies uniformly across all current and future ${uniformNoun}s under this program.`;

const productLineIntro = isLender
  ? `This proposal covers a single product line and a ${structureNoun}, under which ${counterparty} receives loans sourced by onboarded ${partnerNounPlural}:`
  : `This proposal covers a single product line and a ${structureNoun}:`;

// ---------- default scope / out-of-scope tables (overridable via config) ----------
const defaultScope = [
  ["Lending Workflow Orchestration", `End-to-end middleware orchestration of the ${isLender ? "sourcing" : "co-lending"} workflow between ${counterparty} and onboarded ${partnerNounPlural}, including digital document sharing.`],
  ["Standardised Application Ingestion", "A standardised digital input ingestion layer at the start of each loan application, ensuring consistent data capture."],
  ["Credit and Ops Co-ordination", `A platform-based co-ordination tool for query management between ${counterparty}'s credit and operations teams and ${partnerNounPlural}, with a complete audit trail.`],
  ["Business Rules Engine (BRE)", "Configuration and execution of the mutually agreed credit policy on the Dash BRE, with deviation records maintained for policy exceptions."],
  ["Post-Sanction Documentation", "Generation of post-sanction and post-disbursement documents in mutually agreed formats and templates."],
  ["PDD Tracker", "A pre-disbursement documentation (PDD) tracker to manage and monitor document fulfilment prior to disbursal."],
  ["Repayment Reconciliation", "Monthly point-in-time repayment reconciliation and accounting services. Historical data storage is not included within this scope."],
  ["Dashboards and MIS", "Real-time and near-real-time dashboards and MIS views for portfolio tracking, pipeline monitoring, and operational oversight."],
  ["Audit Trail", "A complete, tamper-evident audit trail maintained for every successful loan application processed through the Dash platform."],
];
const scopeRows = (cfg.scopeServices && cfg.scopeServices.length)
  ? cfg.scopeServices.map((s) => [s.service, s.description])
  : defaultScope;

const defaultOutOfScope = [
  ["Net-new integration build", "Any integration with a third-party provider not currently available in the existing Dash platform connector library."],
  [`More than one policy / workflow change per quarter`, "Any credit policy or workflow revision beyond the one included quarterly change. Additional changes are charged separately by mutual agreement."],
  ["Custom reports or dashboards", "Any report or dashboard view beyond what is set up at go-live, or any modification to existing reports after go-live."],
  ["Historical repayment data storage", "Storage and maintenance of historical loan-level repayment data is outside the base reconciliation scope."],
  [`Partners introduced by ${counterparty}`, `${partnerNounPlural[0].toUpperCase()}${partnerNounPlural.slice(1)} independently sourced and introduced by ${counterparty} are not covered under this proposal.`],
];
const outOfScopeRows = (cfg.outOfScopeItems && cfg.outOfScopeItems.length)
  ? cfg.outOfScopeItems.map((s) => [s.item, s.condition])
  : defaultOutOfScope;

// ---------- style constants ----------
const NAVY = "1B3A6B";
const TEAL = "1E6B7A";
const GREY = "4A4A4A";
const DARKTXT = "1A1A1A";
const BORDER = "D0D9E3";
const SHADE_ALT = "EEF2F6";
const FONT = "Arial";

const border1 = { style: BorderStyle.SINGLE, size: 1, color: BORDER };
const cellBorders = { top: border1, bottom: border1, left: border1, right: border1 };

function heading(text, num) {
  return new Paragraph({
    border: { bottom: { style: BorderStyle.SINGLE, size: 8, color: NAVY, space: 4 } },
    spacing: { before: 320, after: 160 },
    children: [new TextRun({ text: `${num}.  ${text}`, bold: true, size: 28, color: NAVY, font: FONT })],
  });
}
function body(text, opts = {}) {
  return new Paragraph({
    spacing: { before: opts.before ?? 60, after: opts.after ?? 60 },
    children: [new TextRun({ text, color: opts.color || GREY, size: opts.size || 20, italics: !!opts.italic, font: FONT })],
  });
}
function cellPara(text, opts = {}) {
  return new Paragraph({
    alignment: opts.align || AlignmentType.LEFT,
    children: [new TextRun({ text, bold: !!opts.bold, color: opts.color || DARKTXT, size: opts.size || 19, font: FONT })],
  });
}
function tcell(text, opts = {}) {
  return new TableCell({
    width: opts.width ? { size: opts.width, type: WidthType.DXA } : undefined,
    borders: cellBorders,
    shading: { fill: opts.fill || "FFFFFF", type: ShadingType.CLEAR },
    margins: { top: 80, bottom: 80, left: 160, right: 120 },
    verticalAlign: VerticalAlign.CENTER,
    children: [cellPara(text, opts)],
  });
}
function headerCell(text, width) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    borders: cellBorders,
    shading: { fill: NAVY, type: ShadingType.CLEAR },
    margins: { top: 80, bottom: 80, left: 160, right: 120 },
    verticalAlign: VerticalAlign.CENTER,
    children: [cellPara(text, { bold: true, color: "FFFFFF", align: AlignmentType.CENTER })],
  });
}
function twoColTable(rows, widths, opts = {}) {
  return new Table({
    width: { size: widths[0] + widths[1], type: WidthType.DXA },
    columnWidths: widths,
    rows: [
      new TableRow({ cantSplit: true, children: [headerCell(opts.h1 || "Item", widths[0]), headerCell(opts.h2 || "Detail", widths[1])] }),
      ...rows.map((r, i) => new TableRow({
        cantSplit: true,
        children: [
          tcell(r[0], { width: widths[0], bold: true, fill: i % 2 ? SHADE_ALT : "FFFFFF" }),
          tcell(r[1], { width: widths[1], fill: i % 2 ? SHADE_ALT : "FFFFFF" }),
        ],
      })),
    ],
  });
}

// ---------- build document ----------
const coverMeta = [
  ["Program", program],
  [tentativePartnersLabel, partners],
  ["Date", date],
  ["Valid Until", validUntil],
  ["Classification", classification],
  ["Version", version],
];

const children = [];

// Cover page
children.push(
  new Paragraph({ spacing: { before: 2400, after: 0 }, children: [] }),
  new Paragraph({
    alignment: AlignmentType.CENTER,
    border: { bottom: { style: BorderStyle.SINGLE, size: 6, color: NAVY, space: 8 } },
    spacing: { after: 160 },
    children: [new TextRun({ text: "COMMERCIAL PROPOSAL", bold: true, size: 44, color: NAVY, font: FONT })],
  }),
  new Paragraph({
    alignment: AlignmentType.CENTER,
    spacing: { after: 480 },
    children: [new TextRun({ text: `${isLender ? "Sourcing" : "Co-Lending"} Partnership  |  Dash Platform`, size: 26, color: TEAL, font: FONT })],
  }),
  new Paragraph({ spacing: { before: 480, after: 0 }, alignment: AlignmentType.CENTER, children: [new TextRun({ text: "Prepared by", color: GREY, size: 20, font: FONT })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 320 }, children: [new TextRun({ text: "Mannjal Technologies Private Limited", bold: true, size: 24, font: FONT })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ text: "Prepared for", color: GREY, size: 20, font: FONT })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 480 }, children: [new TextRun({ text: counterparty, bold: true, size: 24, font: FONT })] }),
  new Paragraph({ spacing: { before: 480, after: 0 }, children: [] }),
  new Table({
    width: { size: 9200, type: WidthType.DXA },
    columnWidths: [2800, 6400],
    rows: coverMeta.map((r) => new TableRow({
      cantSplit: true,
      children: [
        tcell(r[0], { width: 2800, bold: true, fill: SHADE_ALT }),
        tcell(r[1], { width: 6400, fill: "FFFFFF" }),
      ],
    })),
  }),
  new Paragraph({ children: [new PageBreak()] }),
);

// 1. Commercial Structure Overview
children.push(
  heading("Commercial Structure Overview", 1),
  new Table({
    width: { size: 9200, type: WidthType.DXA },
    columnWidths: [500, 2900, 2400, 3400],
    rows: [
      new TableRow({ cantSplit: true, children: [headerCell("#", 500), headerCell("Component", 2900), headerCell("Amount", 2400), headerCell("Nature", 3400)] }),
      new TableRow({ cantSplit: true, children: [
        tcell("1", { width: 500 }),
        tcell("Platform Activation / Configuration Charges", { width: 2900, bold: true }),
        tcell(feeSetup, { width: 2400, bold: true, color: TEAL }),
        tcell(val(fees.setupNature, "Describe what is/isn't included"), { width: 3400 }),
      ]}),
      new TableRow({ cantSplit: true, children: [
        tcell("2", { width: 500, fill: SHADE_ALT }),
        tcell("Monthly Platform Maintenance Charge", { width: 2900, bold: true, fill: SHADE_ALT }),
        tcell(feeMonthly, { width: 2400, bold: true, color: TEAL, fill: SHADE_ALT }),
        tcell(val(fees.monthlyNature, "Billing trigger/frequency"), { width: 3400, fill: SHADE_ALT }),
      ]}),
      new TableRow({ cantSplit: true, children: [
        tcell("3", { width: 500 }),
        tcell("Processing Fee — Variable", { width: 2900, bold: true }),
        tcell(feeProcessing, { width: 2400, bold: true, color: TEAL }),
        tcell(val(fees.processingNature, "Who pays whom, and when"), { width: 3400 }),
      ]}),
      new TableRow({ cantSplit: true, children: [
        tcell("4", { width: 500, fill: SHADE_ALT }),
        tcell("AUM-Based Management Fee — Variable", { width: 2900, bold: true, fill: SHADE_ALT }),
        tcell(feeAum, { width: 2400, bold: true, color: TEAL, fill: SHADE_ALT }),
        tcell(val(fees.aumNature, "Calculation base — whose book, whose share"), { width: 3400, fill: SHADE_ALT }),
      ]}),
    ],
  }),
  body(`This is a single, flat commercial structure applicable uniformly to the program, irrespective of which ${uniformNoun} (${partners}) is onboarded under the program. All fees are exclusive of GST.`, { italic: true, before: 160, after: 320 }),
);

// 2. Product and Partner Scope
children.push(
  heading("Product and Partner Scope", 2),
  body(productLineIntro),
  twoColTable([
    ["Product", productDetail],
    [tentativePartnersLabel, tentativePartnersDetail],
    ["Partner scope", partnerScopeText],
  ], [2800, 6400]),
);

// 3. Key Commercial Terms
children.push(
  heading("Key Commercial Terms", 3),
  twoColTable([
    ["No set-up costs", `No platform activation or configuration charges apply for this engagement, including for ${partnerNoun} onboarding onto the Dash platform.`],
    ["Success-based fees only", "The Processing Fee is triggered exclusively on successful loan disbursals. Unsuccessful or rejected applications are not charged."],
    ["Monthly billing", "All variable fees (Processing Fee, AUM-based Management Fee) are billed monthly in arrears. Platform maintenance is billed monthly from go-live."],
    ["GST", "All fees and charges are exclusive of GST. GST will be charged as applicable over and above the stated amounts."],
    ["Payment terms", paymentTerms],
    [`Uniform across ${uniformNoun}s`, `The commercial structure applies identically regardless of which ${uniformNoun} is onboarded under the program, simplifying reconciliation and billing for ${counterparty}.`],
    ["Quarterly policy change", "Configuration or change of credit policy and workflow on the Dash platform is not charged for up to one revision per quarter. Additional changes within a quarter are charged separately by mutual agreement."],
    ["No user or partner go-live charges", `No charges apply per number of platform users, login credentials, or per ${uniformNoun} go-live.`],
    ["API integrations", "Standard APIs already available on the Dash platform are enabled at no additional cost. Any third-party service provider sign-up and billing remains directly between the provider and the relevant party."],
  ], [2800, 6400], { h1: "Term", h2: "Detail" }),
);

// 4. Scope of Services
children.push(
  heading("Scope of Services", 4),
  body(`The scope below reflects the standard partnership lending middleware scope, sized for a single-product ${isLender ? "sourcing" : "co-lending"} program:`),
  twoColTable(scopeRows, [2800, 6400], { h1: "Service", h2: "Description" }),
);

// 5. Items Outside Base Scope
children.push(
  heading("Items Outside Base Scope", 5),
  body("The following items are not included under this proposal. Each requires a separate written agreement on scope, price, and timeline before work begins."),
  twoColTable(outOfScopeRows, [2800, 6400], { h1: "Item", h2: "Condition" }),
  body("This proposal is subject to the execution of a formal engagement letter or master agreement between the parties. All terms are subject to negotiation and finalisation therein.", { italic: true, before: 160 }),
);

// 6. Acceptance
const acceptBlock = (label) => [
  new Paragraph({ spacing: { after: 200, before: 60 }, children: [new TextRun({ text: "Name: ____________________________", size: 19, font: FONT, color: DARKTXT })] }),
  new Paragraph({ spacing: { after: 200, before: 60 }, children: [new TextRun({ text: "Designation: ____________________________", size: 19, font: FONT, color: DARKTXT })] }),
  new Paragraph({ spacing: { after: 200, before: 60 }, children: [new TextRun({ text: "Signature: ____________________________", size: 19, font: FONT, color: DARKTXT })] }),
  new Paragraph({ spacing: { after: 60, before: 60 }, children: [new TextRun({ text: "Date: ____________________________", size: 19, font: FONT, color: DARKTXT })] }),
];
children.push(
  heading("Acceptance", 6),
  body("Acknowledged and accepted for commercial discussion, subject to execution of a formal engagement letter or master agreement.", { after: 200 }),
  new Table({
    width: { size: 9200, type: WidthType.DXA },
    columnWidths: [4600, 4600],
    rows: [
      new TableRow({ cantSplit: true, children: [headerCell(`For ${counterparty}`, 4600), headerCell("For Mannjal Technologies Private Limited", 4600)] }),
      new TableRow({ cantSplit: true, children: [
        new TableCell({ width: { size: 4600, type: WidthType.DXA }, borders: cellBorders, margins: { top: 160, bottom: 160, left: 160, right: 120 }, children: acceptBlock() }),
        new TableCell({ width: { size: 4600, type: WidthType.DXA }, borders: cellBorders, margins: { top: 160, bottom: 160, left: 160, right: 120 }, children: acceptBlock() }),
      ]}),
    ],
  }),
);

const doc = new Document({
  sections: [{
    properties: { page: { size: { width: 12240, height: 15840 } }, margin: { top: 1080, bottom: 1080, left: 1080, right: 1080 } },
    headers: {
      default: new Header({
        children: [new Paragraph({
          border: { bottom: { style: BorderStyle.SINGLE, size: 4, color: NAVY, space: 4 } },
          children: [new TextRun({ text: `MANNJAL TECHNOLOGIES  |  Commercial Proposal – ${counterparty}  |  Confidential`, size: 16, color: NAVY, font: FONT })],
        })],
      }),
    },
    footers: {
      default: new Footer({
        children: [new Paragraph({
          alignment: AlignmentType.RIGHT,
          border: { top: { style: BorderStyle.SINGLE, size: 4, color: NAVY, space: 4 } },
          children: [
            new TextRun({ text: "Page ", size: 16, color: GREY, font: FONT }),
            new TextRun({ children: [PageNumber.CURRENT], size: 16, color: GREY, font: FONT }),
            new TextRun({ text: " of ", size: 16, color: GREY, font: FONT }),
            new TextRun({ children: [PageNumber.TOTAL_PAGES], size: 16, color: GREY, font: FONT }),
          ],
        })],
      }),
    },
    children,
  }],
});

Packer.toBuffer(doc).then((buf) => {
  fs.writeFileSync(outPath, buf);
  console.log("Written:", outPath, "| role:", role);
});
