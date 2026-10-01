/*
 * Mannjal Originator Scope of Work generator ("Scope of Work for Dash Platform Enablement — Sourcing Partner").
 *
 * Usage:
 *   node generate_scope_of_work.js [config.json] [output.docx]
 *
 * Mirrors mannjal-bd-document-suite/scripts/generate_scope_of_work.js structure and section
 * numbering, but content is flipped for the SOURCING side of the relationship: {CP} originates
 * or refers applications; Mannjal's partner lender retains credit sanction and disbursement
 * authority; Mannjal is the technology/workflow layer connecting the two. See
 * references/regulatory_positioning.md for why the nbfc / fintech_dsa_bc split matters.
 *
 * Requires: npm i -g docx
 */
const fs = require("fs");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  Footer, AlignmentType, WidthType, ShadingType, BorderStyle, VerticalAlign, PageNumber,
} = require("docx");

const DARK = "141414", GREY = "6B6B6B", LIGHT = "F7F7F7", AMBER = "F2B632", CW = 9360;
const cb = { style: BorderStyle.SINGLE, size: 1, color: "E2E2E2" };
const cellBorders = { top: cb, bottom: cb, left: cb, right: cb };
const M = { top: 80, bottom: 80, left: 140, right: 140 };

const ROLE_NOUN = { nbfc: "Company", fintech_dsa_bc: "Partner" };

// Sourcing-model bullets by originator type — see references/regulatory_positioning.md.
// Every model is presented as configurable/available "where applicable and mutually agreed in
// writing" — never asserted as already confirmed.
const SOURCING_MODELS = {
  nbfc: [
    "Co-lending (CLM) as the originating NBFC partner to a bank/SFB — subject to the bilateral Master Agreement executed by {CP} and its co-lending bank/SFB partner",
    "BC-led / LSP-led sourcing and referral, as originator",
    "On-lending and assignment/securitisation of {CP}'s own originated pool to a bank or HFC — subject to {CP}'s own regulatory eligibility and the acquiring institution's TLE-compliant policy",
    "Government scheme-linked sourcing workflows",
  ],
  fintech_dsa_bc: [
    "BC-led sourcing and referral under the RBI outsourcing / Business Correspondent framework",
    "DSA-led referral, per {CP}'s registered DSA arrangement with the lending partner",
    "Digital lead-sourcing via {CP}'s own app/website — subject to the RBI Digital Lending Directions (LSP disclosure, data-handling and first-loss-default-guarantee requirements) where applicable",
    "Government scheme-linked sourcing workflows",
  ],
};

const REGULATORY_ANCHOR_SOW = {
  nbfc:
    "This engagement operates within the RBI Co-Lending Model framework (November 2020 circular), with {CP} acting " +
    "as the originating NBFC. Blended-rate structuring, KYC and credit appraisal responsibilities for {CP}'s share " +
    "of the loan remain with {CP} as originator, subject to {CP}'s own board-approved co-lending policy and " +
    "confirmation with its co-lending bank/SFB partner(s).",
  fintech_dsa_bc:
    "This engagement operates as a sourcing/referral relationship under the RBI outsourcing and Business " +
    "Correspondent framework, and — where sourcing occurs through {CP}'s own digital app or website — the RBI " +
    "Digital Lending Directions (LSP disclosure, first-loss-default-guarantee and data-handling requirements). " +
    "{CP} sources and refers borrower applications; credit sanction, disbursement and the lending relationship " +
    "itself remain solely with Mannjal's partner lender, never with {CP} or Mannjal.",
};

const DEFAULT = {
  counterparty: "Reference Fintech Partners Private Limited",
  originatorType: "fintech_dsa_bc",
  version: "v1.0",
  classification: "Confidential",
  subject: "Scope of Work for Dash Platform Enablement for Partner-Led Sourcing Programs",
  sourcingModels: null, // null => use SOURCING_MODELS[originatorType]
  regulatoryAnchor: null, // null => use REGULATORY_ANCHOR_SOW[originatorType]
};

function loadConfig(argPath) {
  const cfg = JSON.parse(JSON.stringify(DEFAULT));
  if (argPath && fs.existsSync(argPath)) Object.assign(cfg, JSON.parse(fs.readFileSync(argPath, "utf8")));
  if (!cfg.sourcingModels) cfg.sourcingModels = SOURCING_MODELS[cfg.originatorType] || SOURCING_MODELS.fintech_dsa_bc;
  if (!cfg.regulatoryAnchor) cfg.regulatoryAnchor = REGULATORY_ANCHOR_SOW[cfg.originatorType] || REGULATORY_ANCHOR_SOW.fintech_dsa_bc;
  return cfg;
}

function fill(s, cfg) {
  const role = ROLE_NOUN[cfg.originatorType] || "Partner";
  return s.replace(/\{CP\}/g, cfg.counterparty).replace(/\{ROLE\}/g, role).replace(/\{Role\}/g, role);
}

function p(text, opts = {}) {
  const { bold, italics, size = 20, color = DARK, spacingAfter = 140, bullet, alignment } = opts;
  return new Paragraph({
    alignment,
    bullet: bullet ? { level: 0 } : undefined,
    spacing: { after: spacingAfter },
    children: [new TextRun({ text, bold, italics, size, color, font: "Calibri" })],
  });
}

function h1(text) {
  return new Paragraph({
    spacing: { before: 260, after: 140 },
    border: { bottom: { style: BorderStyle.SINGLE, size: 4, color: AMBER, space: 4 } },
    children: [new TextRun({ text, bold: true, size: 24, color: DARK, font: "Calibri" })],
  });
}

function h2(text) {
  return new Paragraph({
    spacing: { before: 160, after: 100 },
    children: [new TextRun({ text, bold: true, size: 20, color: DARK, font: "Calibri" })],
  });
}

function bullets(items, cfg, opts = {}) {
  return items.map((t) => p(fill(t, cfg), { size: 19, spacingAfter: 90, bullet: true, ...opts }));
}

function cell(text, { bold = false, shade = "FFFFFF", color = DARK, width, italics = false } = {}) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    shading: { type: ShadingType.CLEAR, fill: shade },
    borders: cellBorders,
    margins: M,
    verticalAlign: VerticalAlign.TOP,
    children: Array.isArray(text)
      ? text.map((line) => new Paragraph({ spacing: { after: 60 }, children: [new TextRun({ text: line, bold, italics, size: 18, color, font: "Calibri" })] }))
      : [new Paragraph({ children: [new TextRun({ text, bold, italics, size: 18, color, font: "Calibri" })] })],
  });
}

function twoColTable(headers, rows, widths = [3200, CW - 3200]) {
  const headerRow = new TableRow({
    tableHeader: true,
    children: headers.map((htext, i) => cell(htext, { bold: true, shade: DARK, color: "FFFFFF", width: widths[i] })),
  });
  const bodyRows = rows.map(
    (r, idx) =>
      new TableRow({
        children: r.map((val, i) => cell(val, { shade: idx % 2 ? LIGHT : "FFFFFF", width: widths[i], bold: i === 0 })),
      })
  );
  return new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: widths, rows: [headerRow, ...bodyRows] });
}

function coverBlock(cfg) {
  const rows = [
    ["VERSION", cfg.version],
    ["CLASSIFICATION", cfg.classification],
    ["PREPARED FOR", cfg.counterparty],
    ["PREPARED BY", "Mannjal Technologies Pvt. Ltd."],
    ["SUBJECT", fill(cfg.subject, cfg)],
  ];
  return [
    p("SCOPE OF WORK FOR DASH PLATFORM ENABLEMENT", { bold: true, size: 30, spacingAfter: 60 }),
    p(cfg.counterparty, { size: 22, color: GREY, spacingAfter: 240 }),
    ...rows.map(([k, v]) =>
      new Paragraph({
        spacing: { after: 80 },
        children: [
          new TextRun({ text: k + "  ", bold: true, size: 19, color: DARK, font: "Calibri" }),
          new TextRun({ text: v, size: 19, color: GREY, font: "Calibri" }),
        ],
      })
    ),
  ];
}

async function build(cfg, outPath) {
  const role = ROLE_NOUN[cfg.originatorType] || "Partner";
  const children = [];

  children.push(...coverBlock(cfg));

  children.push(h1("1.0 Objective"));
  children.push(
    p(fill(
      `Mannjal Technologies Private Limited ("Mannjal") will make its Dash Platform available to {CP} (the "${role}"), ` +
        `together with agreed configuration and operational support, to enable, manage, and scale {CP}'s sourcing and ` +
        `application-referral programs into Mannjal's network of lending partners.`, cfg)),
    p("Dash is a configurable middleware and workflow-orchestration platform. It is intended to support application " +
        "intake, document handling, workflow movement, operational coordination, auditability, and reconciliation " +
        "support across {CP}'s sourcing programs.".replace("{CP}", cfg.counterparty)),
    p(fill(cfg.regulatoryAnchor, cfg)),
    p(fill(
      `Mannjal's partner lender retains full ownership of and control over credit policy, underwriting standards, ` +
        `approval authority, lending decisions, and all associated regulatory obligations for the loan. Dash executes ` +
        `rules, thresholds, and workflows as configured to route sourced applications for lender review; it does not ` +
        `exercise credit discretion and {CP} is not the lender or system of record for the underlying loan.`, cfg))
  );

  children.push(h1("2.0 Technology Enablement Services — Dash Platform"));
  children.push(h2("2.1 Platform Access and Infrastructure"));
  children.push(p(fill(`Mannjal shall provide {CP} with secure, authenticated access to the Dash Platform through:`, cfg)));
  children.push(...bullets([
    "Web-based user interface(s)",
    "API-based integration endpoints",
    "Role-based access controls",
    "Multi-user workflow access with maker-checker controls",
  ], cfg));
  children.push(p(
    "The platform supports configurable deployment models for BC, DSA, digital-lead and co-lending-originator " +
    "sourcing programs. The hosting environment, infrastructure provisioning, and related security controls are " +
    "addressed in Section 7.0 (Exclusions from Scope) and Section 9.0 (Dependencies and Assumptions)."
  ));

  children.push(h2("2.2 Platform Configuration and Workflow Enablement"));
  children.push(p(fill(
    `Mannjal shall configure the platform to {CP}'s written specifications and the lending partner's approved intake ` +
    `requirements. Credit logic, eligibility criteria, scoring and thresholds applied to sourced applications are ` +
    `defined and owned by the lending partner; Mannjal configures the platform to route applications accordingly.`, cfg)));
  children.push(p("Configuration may include:", { spacingAfter: 80 }));
  children.push(...bullets([
    "Sourcing-program and product parameters",
    "Intake checklists and completeness criteria, as specified by the lending partner",
    "Application routing rules to matched lending partners",
    `Multi-level status-tracking and escalation workflows for ${role === "Company" ? "the Company's" : "the Partner's"} operations team`,
  ], cfg));

  children.push(h2("2.3 Integration Enablement"));
  children.push(p(fill(
    `Mannjal shall enable integration between {CP}'s systems (app, website, field-sourcing tools, or CRM, as ` +
    `applicable) and the Dash platform, and between Dash and the lending partner's LOS/LMS, subject to provider ` +
    `availability, credentials, and mutually agreed integration plans. Indicative integrations include API-based ` +
    `application submission, bureau/KYC/CKYC verification enablement, and e-Sign/e-NACH workflow enablement.`, cfg)));

  children.push(h2("2.4 Sourcing Workflow Orchestration"));
  children.push(p(fill(`Through a single workflow framework, the platform supports {CP} in managing sourced applications across the lending partner(s) in Mannjal's network. Orchestration capabilities include:`, cfg), { spacingAfter: 80 }));
  children.push(...bullets([
    "Visibility into application status and pipeline movement", "End-to-end audit trails across the sourcing and lending stages",
    "Document exchange between {CP} and the lending partner", "Workflow routing to the matched lending partner",
    "Status and rejection-reason visibility back to {CP}",
  ], cfg));

  children.push(h2("2.5 Operational Workflow Management"));
  children.push(p("The platform supports execution and monitoring of operational workflows across the sourcing-to-disbursement lifecycle, including:", { spacingAfter: 80 }));
  children.push(...bullets([
    "Lead intake and application creation", "Document management and completeness tracking",
    "Routing to the matched lending partner and status tracking", "Disbursal-readiness and payout-tracking workflows",
    "Post-disbursal payout reconciliation support", "Exception management and audit-trail maintenance",
  ], cfg));

  children.push(h2("2.6 Training and Change Management"));
  children.push(p(fill(`Mannjal shall conduct training for {CP}'s authorized users and operational teams, covering platform navigation and usage, application intake and workflow execution, documentation standards, and reporting/reconciliation dashboard usage.`, cfg)));
  children.push(p("Relevant user manuals, process guides, and training material shall be shared. Training volumes, sessions, and mode (remote or onsite) will be mutually agreed."));

  children.push(h2("2.7 Technical Support and Service Management"));
  children.push(p("Mannjal shall provide application-level technical and operational support, covering:", { spacingAfter: 80 }));
  children.push(...bullets(["Platform-related troubleshooting", "User-access management", "Workflow-configuration support", "API and integration coordination", "Incident reporting and resolution tracking"], cfg));
  children.push(p("Mannjal shall use commercially reasonable efforts to maintain availability of the Dash application layer and to resolve issues in a timely manner. Specific service levels, response and resolution targets, and support hours, if any, will be set out in the separate engagement letter or onboarding agreement."));

  children.push(h2("2.8 Monitoring, Security and Auditability"));
  children.push(p("In respect of the Dash application layer, Mannjal shall maintain:", { spacingAfter: 80 }));
  children.push(...bullets(["Application-level availability and performance monitoring", "Application security patching and platform maintenance", "User-activity tracking and audit logs", "Workflow-level audit trails", "Document version tracking", "API-activity monitoring"], cfg));
  children.push(p(fill(`Data collected by {CP} in the course of sourcing remains subject to {CP}'s and the lending partner's own data-protection obligations. The platform is designed to support operational transparency and audit readiness across {CP}'s sourcing programs.`, cfg)));

  children.push(h2("2.9 Reporting and Payout Reconciliation"));
  children.push(p("Mannjal shall provide a set of configurable dashboards and reports, as mutually agreed during configuration, providing visibility into:", { spacingAfter: 80 }));
  children.push(...bullets(["Application volumes and funnel tracking", "Turnaround times (TATs) from sourcing to disbursement", "Approval and rejection trends", "Payout-eligible application tracking and reconciliation support against the lending partner's records", "Exception and pending-case monitoring"], cfg));
  children.push(p("Report and dashboard views beyond the agreed configured set are treated as custom MIS and are addressed in Section 7.0."));

  children.push(h2("2.10 Process Documentation and Governance Support"));
  children.push(p(fill(`Mannjal shall collaborate with {CP} to develop and maintain operational playbooks, intake SOPs, process-flow diagrams, and escalation frameworks for the agreed scope. Such documentation supports execution and governance alignment but shall not modify the commercial or legal terms agreed between the parties.`, cfg)));

  children.push(h1("3.0 Sourcing Models in Scope"));
  children.push(p(fill("The following sourcing/origination models are configurable on the platform for {CP}, subject to the caveats noted against each — none are asserted as already confirmed or in effect:", cfg), { spacingAfter: 80 }));
  children.push(...bullets(cfg.sourcingModels, cfg));
  children.push(p(fill("Decision boundary. {CP}'s role is sourcing, referral and — for a confirmed co-lending NBFC originator only — origination of its own book share. It does not extend to credit sanction, disbursement, or the lending relationship with the borrower, all of which remain with Mannjal's partner lender at all times.", cfg)));

  children.push(h1("4.0 Sourcing / Application Workflow Scope"));
  children.push(p(fill("The following describes how the platform supports each stage of the sourcing lifecycle. At every stage, credit assessment, eligibility logic, and approval decisions are owned and made by Mannjal's partner lender. {CP} sources, refers, and (where applicable as a co-lending NBFC originator) contributes its own credit appraisal for its book share; the platform applies the lending partner's configured rules and routes outputs accordingly.", cfg)));

  const stages = [
    ["4.1 Data Ingestion and Application Intake", [
      "Ingestion of structured data from {CP}'s app, website, field-sourcing tools, or uploaded files (CSV or Excel)",
      "Mapping and normalization of ingested data into a unified applicant record on the platform",
      "Storage of documents and workflow outputs in a structured repository against each application",
      "API enablement and workflow ingestion for {CP}'s systems (subject to Section 2.3 dependencies)",
    ]],
    ["4.2 Completeness Check and Validation", [
      "Automated validation of applications against configurable completeness checklists set by the lending partner",
      "Automated query management and workflow escalation for missing information, routed back to {CP}",
      "Integration enablement for PAN, Aadhaar, CKYC, bureau, and related verification services (subject to provider availability and credentials)",
      "Movement to the lending partner's credit stage only after completeness clearance",
    ]],
    ["4.3 Routing and Eligibility Pre-Check", [
      "Deployment of a configurable rules layer that applies the lending partner's stated eligibility criteria to route applications appropriately",
      "Application of bureau-score and basic eligibility pre-checks per the lending partner's configured rules, where agreed",
      "Generation of a rules-based routing output for the lending partner's review and credit decision",
      "The platform does not make or substitute for the lending partner's credit decision at this or any stage",
    ]],
    ["4.4 Lender Decision and Status Visibility", [
      "Recording of the lending partner's sanction decision status (approved / declined / query) as communicated back through the workflow",
      "Status and rejection-reason visibility to {CP} for sourcing-side follow-up",
      "No sanction, disbursement, or credit-discretion authority is exercised by {CP} or Mannjal at this stage",
    ]],
    ["4.5 Post-Sanction Documentation Support", [
      "Structured data and document formatting to support the lending partner's documentation process",
      "E-sign and e-NACH workflow status tracking (subject to provider availability)",
      "Exception handling and workflow escalation back to {CP} where sourcing-side follow-up is needed",
    ]],
    ["4.6 Disbursement-Readiness Tracking", [
      "Disbursal-coordination workflow visibility (disbursal execution remains with the lending partner)",
      "Structured data outputs for the lending partner's LMS",
      "No fund handling by Mannjal or {CP} at any stage",
    ]],
    ["4.7 Post-Disbursement and Payout Reconciliation", [
      "Payout-eligible application tracking against the lending partner's disbursement records",
      "Reconciliation support for {CP}'s payout claims",
      "PDD follow-up and closure-workflow visibility, where agreed with the lending partner",
    ]],
  ];
  stages.forEach(([title, items]) => {
    children.push(h2(title));
    children.push(...bullets(items, cfg));
  });

  children.push(h1("5.0 Delivery Phases, Milestones and Duration"));
  children.push(p(fill("The engagement will be delivered in the phases set out below. All durations are indicative and non-binding, and are subject to the dependencies and assumptions in Section 9.0, {CP}'s review and sign-off cycles, lending-partner and third-party provider readiness, and contractual closure. The definitive schedule will be confirmed in a mutually agreed project plan at kick-off.", cfg)));
  children.push(twoColTable(
    ["Phase", "Weeks / Duration"],
    [
      ["Phase 1 — Kick-off and Scope Confirmation", "Weeks 1–2 — Governance setup, SPOC nomination, receipt of {CP}'s and the lending partner's written specifications, integration plan confirmation.".replace("{CP}", cfg.counterparty)],
      ["Phase 2 — Platform Deployment and Configuration", "Weeks 2–5 — Deployment; sourcing-program setup; intake and routing configuration; roles, access, maker-checker controls."],
      ["Phase 3 — Integrations (runs in parallel)", "Weeks 3–7 — Bureau, KYC/CKYC, eSign/eNACH, {CP}-system and lending-partner LOS/LMS data exchange, subject to provider readiness and approvals.".replace("{CP}", cfg.counterparty)],
      ["Phase 4 — UAT, Training and Sign-off", "Weeks 6–9 — System/UAT with {CP}'s teams; defect resolution; training; documentation handover.".replace("{CP}", cfg.counterparty)],
      ["Phase 5 — Go-Live and Pilot", "Weeks 9–10 — Controlled pilot with the matched lending partner; first live sourced application through disbursement; close monitoring."],
      ["Phase 6 — Stabilization and Steady State", "90 days from first live disbursal — Post-go-live support per Section 8.0; performance review; transition to steady state."],
    ],
    [3400, CW - 3400]
  ));
  children.push(p("Indicative end-to-end duration is approximately 10 weeks from kick-off to pilot go-live, with Phase 3 running in parallel with Phases 2 and 4. Onboarding of additional lending partners or integrations beyond the pilot will be planned as subsequent waves under the same governance and change-control framework (Section 10.0).", { spacingAfter: 160 }));

  children.push(h1("6.0 Summary of Inclusions"));
  children.push(p("Subject to the assumptions and dependencies set out in Section 9.0, this engagement includes:", { spacingAfter: 80 }));
  children.push(...bullets(["Platform access and role-based controls", "Configuration of sourcing workflows and routing rules", "Integration and orchestration layer connecting {CP} to the lending partner", "Lifecycle workflow support, from intake to post-disbursement payout tracking", "Application-level support, monitoring, and audit trails", "Configured reporting and reconciliation MIS", "Training", "Process and governance documentation"], cfg));

  children.push(h1("7.0 Exclusions from Scope"));
  children.push(p("The following items are outside the scope of this engagement unless separately agreed in writing.", { spacingAfter: 100 }));
  children.push(twoColTable(
    ["Item", "Clarification / Responsibility"],
    [
      ["Credit sanction, underwriting, and approval decisions", "Lending partner's responsibility at all times."],
      ["Disbursement and fund handling", "Lending partner's responsibility. Mannjal and {CP} do not hold or handle funds.".replace("{CP}", cfg.counterparty)],
      ["Field PD and FI execution", `${cfg.counterparty}'s responsibility, where applicable to the sourcing model.`],
      ["Cloud infrastructure, storage, network, and firewalls", `To be provisioned in ${cfg.counterparty}'s or Mannjal's cloud environment as commercially agreed.`],
      ["Third-party service costs (bureau, KYC, eSign, eNACH, and similar)", "Contracted and paid as commercially agreed between the parties."],
      ["Net-new integrations beyond the agreed integration plan", "Require a separate written agreement."],
      ["Lending partner's LMS / CBS platform", "Lending partner's responsibility. Mannjal provides LMS-compatible structured data output for upload."],
      ["Custom MIS or report views beyond the agreed configured set", "Require a separate written agreement post go-live."],
      ["Legal, technical, and valuation assessments of collateral (where applicable)", "Lending partner or its appointed third-party agencies."],
    ]
  ));

  children.push(h1("8.0 General Terms"));
  [
    "Configuration work will commence on the basis of a signed scope note and execution of a formal engagement letter or onboarding agreement between the parties.",
    "Any change or requirement outside the agreed scope will be handled through the change-control process set out in Section 10.0 and is subject to mutual written agreement.",
    "Mannjal's standard base support covers the Dash application layer: availability on a commercially-reasonable-efforts basis, application-level bug fixes, audit-log access, and user and role management.",
    "Post-go-live operational support for the agreed base workflow is included for ninety (90) calendar days from the date of first live disbursal, after which support continues per the separate engagement letter or onboarding agreement.",
    "Support requests are managed via email, unless an alternative channel is mutually agreed.",
  ].forEach((t, i) => children.push(p(`${i + 1}. ${t}`, { spacingAfter: 90 })));
  children.push(p(fill(`This document is confidential and intended solely for {CP}. It is subject to execution of a formal engagement letter or onboarding agreement between the parties. Commercial terms (including payout/commission structure) are not included in this Scope of Work and will be addressed separately.`, cfg), { italics: true, color: GREY, size: 18 }));

  children.push(h1("9.0 Dependencies and Assumptions"));
  children.push(p("Delivery of the above scope assumes the following. Where these are not met, timelines and deliverables may be affected.", { spacingAfter: 80 }));
  children.push(...bullets([
    "{CP} provides written specifications for its sourcing process, intake checklists, and any credit-appraisal role it retains for its own book share (co-lending NBFC originators only).",
    "The lending partner provides its eligibility criteria, thresholds, and document requirements for configuration.",
    "{CP} provisions and maintains access to its own systems (app, website, field tools) required for integration.",
    "The parties arrange all third-party services (bureau, KYC, eSign, eNACH, and similar) under their own contracts and credentials, and confirm their availability.",
    "Integrations are subject to provider availability, credentials, approvals, commercial arrangements, and technical feasibility. The deliverable integration set is confirmed in a mutually agreed integration plan.",
    "{CP} provides timely access to authorized stakeholders, test data, sign-offs, and approvals at each stage.",
    "Document templates, branding, and regulatory disclosures required of {CP} under its own licence/registration are prepared and approved by {CP}.",
  ], cfg));

  children.push(h1("10.0 Change Control and Acceptance"));
  children.push(p("Change Control. Any requirement outside the agreed scope, integration plan, or configured report set is treated as a change request. Change requests will be documented, assessed for effort and impact, and proceed only on mutual written agreement. Commercial impact, if any, is handled under the separate engagement terms."));
  children.push(p(fill("Acceptance. Configuration and workflow deliverables are subject to {CP}'s review and written sign-off against the agreed specifications. Stage-wise acceptance criteria, where required, will be mutually agreed before the relevant build commences.", cfg)));

  children.push(h1("11.0 Role Boundary and Regulatory Position"));
  children.push(...bullets([
    "Mannjal's partner lender retains full control over credit policy, underwriting standards, approval authority, lending decisions, disbursement, and all applicable regulatory obligations for the loan.",
    "{CP} sources and refers applications and, where it is a confirmed co-lending NBFC originator, retains KYC and credit-appraisal responsibility for its own book share only, subject to its board-approved co-lending policy.",
    "Mannjal acts solely as a technology, workflow-orchestration, and middleware provider connecting {CP} to the lending partner.",
    "Neither {CP} nor Mannjal takes credit decisions, exercises underwriting discretion, owns lending policy, acts as lender, or assumes regulated-lender obligations for the loan.",
    "The platform applies the lending partner's configured rules to route sourced data. It does not independently interpret borrower data for the purpose of credit approval.",
    "Mannjal does not guarantee approvals, disbursals, payouts, or portfolio outcomes.",
    "Neither {CP} nor Mannjal holds or handles borrower or payout funds at any stage; settlement occurs directly between the lending partner and {CP}.",
    "Third-party integrations are subject to provider availability, access approvals, technical feasibility, and applicable commercial arrangements.",
    "Nothing in this Scope of Work shall be construed as delegating lending or credit decision-making authority to {CP} or Mannjal.",
  ], cfg));

  children.push(h1("12.0 Acceptance and Sign-off"));
  children.push(p("This Scope of Work is agreed and accepted by the authorized signatories of the parties below, subject to and read together with the engagement letter or onboarding agreement executed between the parties.", { spacingAfter: 160 }));
  children.push(twoColTable(
    ["For Mannjal Technologies Private Limited", "For " + cfg.counterparty],
    [[["Name:", "", "Designation:", "", "Signature:", "", "Date:"], ["Name:", "", "Designation:", "", "Signature:", "", "Date:"]]],
    [CW / 2, CW / 2]
  ));

  const doc = new Document({
    sections: [
      {
        properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 900, bottom: 900, left: 1000, right: 1000 } } },
        footers: {
          default: new Footer({
            children: [
              new Paragraph({
                alignment: AlignmentType.CENTER,
                children: [
                  new TextRun({ text: `Mannjal Technologies Pvt. Ltd.  |  ${cfg.classification}  |  Scope of Work — ${cfg.counterparty}  |  Page `, size: 14, color: GREY, font: "Calibri" }),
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
build(cfg, outPath || "Mannjal_Originator_Scope_of_Work.docx").then(() => console.log("Written:", outPath));
