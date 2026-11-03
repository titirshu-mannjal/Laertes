/*
 * Mannjal Scope of Work generator ("Scope of Work for Dash Platform Enablement").
 *
 * Usage:
 *   node generate_scope_of_work.js [config.json] [output.docx]
 *
 * With no config, reproduces the canonical Capital Small Finance Bank SOW (v1.2).
 * Pass a JSON config to retarget bank name, entity type, version, and the
 * partnership-model list in Section 2.2 (filtered/hedged per entity type —
 * see references/regulatory_positioning.md). Omitted fields fall back to default.
 *
 * Requires: npm i -g docx
 */
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell,
  Footer, AlignmentType, WidthType, ShadingType, BorderStyle, VerticalAlign, PageNumber,
} = require("docx");

const DARK = "141414", GREY = "6B6B6B", LIGHT = "F7F7F7", AMBER = "F2B632", CW = 9360;
const cb = { style: BorderStyle.SINGLE, size: 1, color: "E2E2E2" };
const cellBorders = { top: cb, bottom: cb, left: cb, right: cb };
const M = { top: 80, bottom: 80, left: 140, right: 140 };

const ROLE_NOUN = { bank: "Bank", sfb: "Bank", nbfc: "Company", ucb: "Bank" };

// Default partnership-model bullets by entity type — see references/regulatory_positioning.md.
// Every model is presented as configurable/available "where applicable and mutually agreed in
// writing" — never asserted as already confirmed. For SFB/NBFC/UCB counterparties, co-lending and
// DA/PTC lines carry an explicit confirmation caveat because eligibility depends on the
// counterparty's own board-approved policy, PSL headroom and TLE/CLM documentation, which Mannjal
// cannot certify on the counterparty's behalf.
const PARTNERSHIP_MODELS = {
  bank: [
    "BC-led sourcing and servicing",
    "Co-lending (CLM), per RBI's Co-Lending Model guidelines",
    "Direct Assignment (DA)",
    "Securitisation-related operational workflows, per the Transfer of Loan Exposures (TLE) Directions",
    "Government scheme-linked lending workflows",
  ],
  sfb: [
    "BC-led sourcing and servicing",
    "Co-lending (CLM) — subject to confirmation of the Bank's board-approved co-lending policy and PSL/ANBC headroom",
    "Direct Assignment (DA) / PTC portfolio purchase — subject to confirmation under the Bank's TLE-compliant policy",
    "Securitisation-related operational workflows — subject to confirmation under TLE",
    "Government scheme-linked lending workflows",
  ],
  nbfc: [
    "BC-led / LSP-led sourcing and servicing, as originator",
    "Co-lending (CLM) as the originating NBFC partner to a bank/HFC — subject to the bilateral Master Agreement executed by the Company and its bank/HFC partner",
    "On-lending and assignment/securitisation of the Company's own originated pool to a bank or HFC — subject to the Company's own regulatory eligibility and the acquiring institution's TLE-compliant policy",
    "Government scheme-linked lending workflows",
  ],
  ucb: [
    "BC-led sourcing and servicing",
    "Co-lending / DA-PTC participation — subject to confirmation under the UCB-specific prudential and PSL circulars applicable to the Bank",
    "Government scheme-linked lending workflows",
  ],
};

const DEFAULT = {
  counterparty: "Capital Small Finance Bank",
  counterpartyType: "bank",
  version: "v1.2",
  classification: "Confidential",
  subject: "Scope of Work for Dash Platform Enablement for Partnership-Led Lending Programs",
  partnershipModels: null, // null => use PARTNERSHIP_MODELS[counterpartyType]
};

function loadConfig(argPath) {
  const cfg = JSON.parse(JSON.stringify(DEFAULT));
  if (argPath && fs.existsSync(argPath)) Object.assign(cfg, JSON.parse(fs.readFileSync(argPath, "utf8")));
  if (!cfg.partnershipModels) cfg.partnershipModels = PARTNERSHIP_MODELS[cfg.counterpartyType] || PARTNERSHIP_MODELS.bank;
  return cfg;
}

function fill(s, cfg) {
  const role = ROLE_NOUN[cfg.counterpartyType] || "Bank";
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
  const role = ROLE_NOUN[cfg.counterpartyType] || "Bank";
  const children = [];

  children.push(...coverBlock(cfg));

  children.push(h1("1.0 Objective"));
  children.push(
    p(
      fill(
        `Mannjal Technologies Private Limited ("Mannjal") will make its Dash Platform available to {CP} (the "${role}"), ` +
          `together with agreed configuration and operational support, to enable, manage, and scale the ${role}'s ` +
          `partnership-led lending programs, including Business Correspondent (BC), sourcing-partner, and related workflows.`,
        cfg
      )
    ),
    p(
      "Dash is a configurable middleware and workflow-orchestration platform. It is intended to support application " +
        "intake, document handling, workflow movement, operational coordination, auditability, and partner management " +
        "across multiple lending programs."
    ),
    p(
      fill(
        `The ${role} retains full ownership of and control over credit policy, underwriting standards, approval authority, ` +
          `lending decisions, and all associated regulatory obligations. Dash executes rules, thresholds, and workflows as ` +
          `configured to the ${role}'s written specifications; it does not exercise credit discretion and is not the lender ` +
          `or system of record.`,
        cfg
      )
    )
  );

  children.push(h1("2.0 Technology Enablement Services — Dash Platform"));
  children.push(h2("2.1 Platform Access and Infrastructure"));
  children.push(p(fill(`Mannjal shall provide the ${role} with secure, authenticated access to the Dash Platform through:`, cfg)));
  children.push(...bullets([
    "Web-based user interface(s)",
    "API-based integration endpoints",
    "Role-based access controls",
    "Multi-user workflow access with maker-checker controls",
  ], cfg));
  children.push(p(
    "The platform supports configurable deployment models for BC, sourcing-partner, and partnership-led lending " +
    "programs. The hosting environment, infrastructure provisioning, and related security controls are addressed " +
    "in Section 7.0 (Exclusions from Scope) and Section 9.0 (Dependencies and Assumptions)."
  ));

  children.push(h2("2.2 Platform Configuration and Workflow Enablement"));
  children.push(p(fill(
    `Mannjal shall configure the platform to the ${role}'s written specifications and approved operational requirements. ` +
    `All credit logic, rules, scoring criteria, eligibility parameters, and thresholds are defined and owned by the ${role}. ` +
    `Mannjal configures the platform to apply them as instructed.`, cfg)));
  children.push(p("Configuration may include:", { spacingAfter: 80 }));
  children.push(...bullets([
    "Product parameters and scheme configurations",
    `Eligibility criteria and the Business Rules Engine (BRE), as specified by the ${role}`,
    `Scoring and validation rules supplied by the ${role}, applied by the platform`,
    "Multi-level approval workflows and authorization hierarchies",
    "Document collection and verification workflows",
    "Compliance checkpoints and audit workflows",
    "Partner-specific workflows and segregation controls",
    "Exception-handling and escalation workflows",
    "User roles, access permissions, and operational controls",
  ], cfg));
  children.push(p(
    "Where applicable and where mutually agreed in writing, the platform may also support configurable workflows for:",
    { spacingAfter: 80 }
  ));
  children.push(...bullets(cfg.partnershipModels, cfg));

  children.push(h2("2.3 Integration and Middleware Services"));
  children.push(p(fill(
    `Mannjal shall provide a middleware and orchestration layer that supports standardized integration between the ${role} ` +
    `and multiple partners or LSPs through a single integration framework. This is intended to reduce reliance on multiple ` +
    `point-to-point integrations and to support faster onboarding of new partners and programs.`, cfg)));
  children.push(p("Subject to provider availability, credentials, approvals, commercial arrangements, and technical feasibility, the platform may support integration with:", { spacingAfter: 80 }));
  children.push(...bullets([
    "LOS / LMS systems", "Credit bureaus", "CKYC / eKYC providers", "Account aggregators and bank-statement analyzers",
    "eSign, eNACH, and payment gateways", "Accounting and reconciliation systems", "Core Banking System (CBS)",
    "Government portals and other third-party APIs",
  ], cfg));
  children.push(p("Specific integrations to be delivered, and their sequencing, will be confirmed in a mutually agreed integration plan. Integrations not listed in that plan are treated as net-new and are addressed in Section 7.0."));

  children.push(h2("2.4 Middleware and Partner Orchestration"));
  children.push(p(fill(`Through a single workflow framework, the platform supports the ${role} in managing multiple BC partners, sourcing partners, LSPs, and lending programs. Orchestration capabilities include:`, cfg), { spacingAfter: 80 }));
  children.push(...bullets([
    "Visibility into partner activity and pipeline movement", "End-to-end audit trails across stakeholders",
    "Partner-level segregation and access controls", "Centralized document exchange", "Workflow routing and orchestration",
    "Partner onboarding and management workflows",
  ], cfg));

  children.push(h2("2.5 Operational Workflow Management"));
  children.push(p("The platform supports execution and monitoring of operational workflows across the lending lifecycle, including:", { spacingAfter: 80 }));
  children.push(...bullets([
    "Lead intake and application creation", "Document management and verification tracking",
    "Credit-workflow movement and approval tracking", "Partner coordination and case management",
    "Disbursal-readiness workflows", "Post-disbursal operational tracking", "Exception management and audit-trail maintenance",
  ], cfg));
  children.push(p("Where mutually agreed, Mannjal may also support operational servicing activities to run the programs without any interruptions. Such managed operational servicing is provided as an outsourced service provider (OSP) engagement and is scoped separately in Section 3.0."));

  children.push(h2("2.6 Training and Change Management"));
  children.push(p(fill(`Mannjal shall conduct training for the ${role}'s authorized users and operational teams, covering platform navigation and usage, workflow execution, documentation standards, reporting and dashboard usage, and operational controls and audit processes.`, cfg)));
  children.push(p("Relevant user manuals, process guides, and training material shall be shared. Training volumes, sessions, and mode (remote or onsite) will be mutually agreed."));

  children.push(h2("2.7 Technical Support and Service Management"));
  children.push(p("Mannjal shall provide application-level technical and operational support, covering:", { spacingAfter: 80 }));
  children.push(...bullets(["Platform-related troubleshooting", "User-access management", "Workflow-configuration support", "API and integration coordination", "Incident reporting and resolution tracking"], cfg));
  children.push(p("Mannjal shall use commercially reasonable efforts to maintain availability of the Dash application layer and to resolve issues in a timely manner. Specific service levels, response and resolution targets, and support hours, if any, will be set out in the separate engagement letter or master agreement."));
  children.push(p("Planned maintenance and upgrades shall be communicated in advance. Availability of the underlying hosting infrastructure is governed by Sections 7.0 and 9.0."));

  children.push(h2("2.8 Monitoring, Security and Auditability"));
  children.push(p("In respect of the Dash application layer, Mannjal shall maintain:", { spacingAfter: 80 }));
  children.push(...bullets(["Application-level availability and performance monitoring", "Application security patching and platform maintenance", "User-activity tracking and audit logs", "Workflow-level audit trails", "Document version tracking", "API-activity monitoring"], cfg));
  children.push(p(fill(`Where the platform is hosted in the ${role}'s cloud environment, infrastructure-level security, patching, network controls, and uptime are the ${role}'s responsibility (see Sections 7.0 and 9.0). The platform is designed to support operational transparency, audit readiness, and ${role} oversight across partnership-led programs.`, cfg)));

  children.push(h2("2.9 Reporting and MIS"));
  children.push(p("Mannjal shall provide a set of configurable dashboards and reports, as mutually agreed during configuration, providing visibility into:", { spacingAfter: 80 }));
  children.push(...bullets(["Application volumes and funnel tracking", "Partner-wise activity", "Approval and rejection trends", "Turnaround times (TATs)", "Disbursal tracking", "Exception and pending-case monitoring", "Audit and compliance reporting"], cfg));
  children.push(p("Report and dashboard views beyond the agreed configured set are treated as custom MIS and are addressed in Section 7.0."));

  children.push(h2("2.10 Process Documentation and Governance Support"));
  children.push(p(fill(`Mannjal shall collaborate with the ${role} to develop and maintain operational playbooks, SOPs and workflow documents, process-flow diagrams, RACI matrices, and governance and escalation frameworks for the agreed scope. Such documentation supports execution and governance alignment but shall not modify the commercial or legal terms agreed between the parties.`, cfg)));

  children.push(h2("2.11 Partnership Coordination Support"));
  children.push(p(fill(`Mannjal shall facilitate operational coordination between the ${role} and its BC partners, originators, LSPs, service providers, and technology partners, to support onboarding efficiency, operational alignment, first-time-right execution, and consistency across programs. Such coordination is operational and technical in nature and does not transfer to Mannjal any responsibility for partner performance, partner obligations, or business outcomes.`, cfg)));

  children.push(h1("3.0 Managed Services — Scope"));
  children.push(p("Where engaged, Mannjal may act as an additional managed services provider performing defined, agreed operational servicing activities on the platform, strictly per the {ROLE}'s documented instructions and within agreed access controls, scope, and service hours. Indicative activities, to be confirmed per engagement, may include:".replace("{ROLE}", role), { spacingAfter: 80 }));
  children.push(...bullets(["Application intake, data-entry, and document-management operations", "Completeness checks, query management, and follow-up coordination", "Workflow movement, case tracking, and exception coordination", "Partner coordination and operational follow-through", "Pre-disbursal QC operations and documentation support", "Post-disbursal operational tracking, PDD follow-up, and reconciliation support", "MIS preparation and operational reporting support"], cfg));
  children.push(p("Decision boundary. Managed servicing is operational execution only. It does not extend to credit assessment, underwriting discretion, approval authority, or lending decisions, all of which remain solely with the " + role + " at all times.", { bold: false }));
  children.push(p(fill(`Outsourcing governance. Any engagement is structured to support the ${role}'s regulatory outsourcing obligations. The ${role} remains the principal and retains accountability, oversight, and audit rights. Mannjal shall support the ${role}'s outsourcing-governance requirements, including access controls, segregation, audit access, business-continuity expectations, and reporting, as mutually agreed and as required under applicable regulatory guidance.`, cfg)));

  children.push(h1("4.0 Partnership / Secured Lending — Workflow Scope"));
  children.push(p("The following describes how the platform supports each stage of the lending lifecycle. At every stage, credit assessment, eligibility logic, and approval decisions are owned and made by the " + role + ". The platform applies the " + role + "'s configured rules and routes outputs accordingly."));

  const stages = [
    ["4.1 Data Ingestion and Application Intake", [
      "Ingestion of structured data from sourcing partners, originators, BC partners, APIs, LOS systems, and uploaded files (CSV or Excel)",
      "Mapping and normalization of ingested data into a unified applicant record on the platform",
      "Storage of documents and workflow outputs in a structured repository against each application",
      "API enablement and workflow ingestion for third-party systems and " + role + "-partner integrations (subject to Section 2.3 dependencies)",
    ]],
    ["4.2 Completeness Check and Validation", [
      "Automated validation of applications against configurable completeness checklists",
      "Automated query management and workflow escalation for missing information",
      "Integration enablement for PAN, Aadhaar, CKYC, bureau, and related verification services (subject to provider availability and " + role + " credentials)",
      "Initiation of bank-statement analysis (BSA) and ingestion of results into CAM and BRE workflows",
      "Movement to the credit stage only after completeness clearance",
    ]],
    ["4.3 BRE and Eligibility Workflow", [
      "Deployment of a configurable Business Rules Engine that applies the " + role + "'s credit policy and eligibility criteria as specified in writing",
      "Application of bureau-score, repayment-behaviour, banking, and FOIR checks per the " + role + "'s configured rules",
      "Capture and routing of property, security, and valuation outputs provided by the " + role + " or its third-party agencies (the platform does not perform legal, technical, or valuation assessments)",
      "Generation of a rules-based eligibility output (for example, Go / No-Go and deviation summary) for the " + role + "'s review and decision",
    ]],
    ["4.4 Approval Workflow", [
      "Straight-through processing for applications that meet the " + role + "'s configured policy criteria, where the " + role + " has authorized STP",
      "Deviation management and configurable approval hierarchy",
      "Multi-level approval workflows with digital audit trails",
      "Recording of the " + role + "'s sanction decision, including approved amount, tenure, pricing, and conditions as determined by the " + role,
    ]],
    ["4.5 Post-Sanction Documentation and E-Signing", [
      "Generation of lender- and program-specific documentation from agreed templates",
      "Operations QC rules engine for pre-disbursal checks",
      "E-sign initiation and status tracking (subject to provider availability)",
      "Exception handling and workflow escalation",
    ]],
    ["4.6 Partnership Lending Bridge", [
      "Lender and partner-specific workflow configuration",
      "Structured data generation and document formatting for partner lenders",
      "Credit-coordination workflows",
      "E-sign and eNACH workflows (subject to provider availability)",
      "Disbursal-coordination workflow management (disbursal execution remains with the " + role + " or lender)",
    ]],
    ["4.7 Post-Disbursement", [
      "Repayment-schedule generation",
      "PDD tracking and closure workflows",
      "LMS-compatible structured data outputs for upload to the " + role + "'s LMS",
      "Reconciliation and accounting workflow support",
      "Partner-wise principal, interest, and fee-sharing reconciliation support (the " + role + " or LMS remains the system of record)",
    ]],
  ];
  stages.forEach(([title, items]) => {
    children.push(h2(title));
    children.push(...bullets(items, cfg));
  });

  children.push(h1("5.0 Delivery Phases, Milestones and Duration"));
  children.push(p("The engagement will be delivered in the phases set out below. All durations are indicative and non-binding, and are subject to the dependencies and assumptions in Section 9.0, the " + role + "'s review and sign-off cycles, third-party provider readiness, and contractual closure. The definitive schedule will be confirmed in a mutually agreed project plan at kick-off."));
  children.push(twoColTable(
    ["Phase", "Weeks / Duration"],
    [
      ["Phase 1 — Kick-off and Scope Confirmation", "Weeks 1–2 — Governance setup, SPOC nomination, receipt of the " + role + "'s written specifications, integration plan confirmation, environment readiness checks."],
      ["Phase 2 — Platform Deployment and Configuration", "Weeks 2–6 — Deployment in the " + role + "'s cloud environment; product/scheme setup; BRE and workflow configuration; roles, access, maker-checker controls."],
      ["Phase 3 — Integrations (runs in parallel)", "Weeks 4–9 — Bureau, KYC/CKYC, BSA, eSign/eNACH, LOS/LMS/CBS data exchange, subject to provider readiness, credentials and approvals."],
      ["Phase 4 — UAT, Training and Sign-off", "Weeks 8–11 — System/UAT with the " + role + "'s teams; defect resolution; training; documentation handover."],
      ["Phase 5 — Go-Live and Pilot", "Weeks 11–12 — Controlled pilot with selected partner(s); first live disbursal; close monitoring."],
      ["Phase 6 — Stabilization and Steady State", "90 days from first live disbursal — Post-go-live support per Section 8.0; performance review; transition to steady state / managed services."],
    ],
    [3400, CW - 3400]
  ));
  children.push(p("Indicative end-to-end duration is approximately 12 weeks from kick-off to pilot go-live, with Phase 3 running in parallel with Phases 2 and 4. Onboarding of additional programs, partners, or integrations beyond the pilot will be planned as subsequent waves under the same governance and change-control framework (Section 10.0). Delays in " + role + "-side inputs, approvals, or third-party provider readiness may extend the indicative timeline correspondingly.", { spacingAfter: 160 }));

  children.push(h1("6.0 Summary of Inclusions"));
  children.push(p("Subject to the assumptions and dependencies set out in Section 9.0, this engagement includes:", { spacingAfter: 80 }));
  children.push(...bullets(["Platform access and role-based controls", "Configuration of workflows and the " + role + "'s rules", "The single-framework integration and orchestration layer", "Lifecycle workflow support, from intake to post-disbursement", "Application-level support, monitoring, and audit trails", "Configured reporting and MIS", "Training", "Process and governance documentation", "Operational coordination across partners"], cfg));

  children.push(h1("7.0 Exclusions from Scope"));
  children.push(p("The following items are outside the scope of this engagement unless separately agreed in writing.", { spacingAfter: 100 }));
  children.push(twoColTable(
    ["Item", "Clarification / Responsibility"],
    [
      ["Lead origination and borrower onboarding", "Partner responsibility."],
      ["Field PD and FI execution", "Partner responsibility."],
      ["Cloud infrastructure, storage, network, and firewalls", "To be provisioned in the " + role + "'s cloud environment (AWS, GCP, or Azure) and managed by the " + role + ". Mannjal-hosted alternatives, if any, are subject to a separate commercial agreement."],
      ["Third-party service costs (bureau, KYC, eSign, eNACH, AA, and similar)", "Contracted and paid directly by the " + role + " using its own credentials."],
      ["Net-new integrations beyond the agreed integration plan", "Require a separate written agreement."],
      ["LMS / CBS platform", "" + role + " responsibility. Mannjal provides LMS/CBS-compatible structured data output for upload."],
      ["Custom MIS or report views beyond the agreed configured set", "Require a separate written agreement post go-live."],
      ["Credit, underwriting, and approval decisions", role + " responsibility at all times."],
      ["Legal, technical, and valuation assessments of collateral", role + " or its appointed third-party agencies."],
    ]
  ));

  children.push(h1("8.0 General Terms"));
  [
    "Configuration work will commence on the basis of a signed scope note and execution of a formal engagement letter or master agreement between the parties.",
    "Any change or requirement outside the agreed scope will be handled through the change-control process set out in Section 10.0 and is subject to mutual written agreement.",
    "Mannjal's standard base support covers the Dash application layer: availability on a commercially-reasonable-efforts basis, application-level bug fixes, audit-log access, and user and role management.",
    "Post-go-live operational support for the agreed base workflow is included for ninety (90) calendar days from the date of first live disbursal, after which support continues per the separate engagement letter or master agreement.",
    "Support requests are managed via email, unless an alternative channel is mutually agreed.",
  ].forEach((t, i) => children.push(p(`${i + 1}. ${t}`, { spacingAfter: 90 })));
  children.push(p(fill(`This document is confidential and intended solely for {CP}. It is subject to execution of a formal engagement letter or master agreement between the parties. Commercial terms are not included in this Scope of Work and will be addressed separately.`, cfg), { italics: true, color: GREY, size: 18 }));

  children.push(h1("9.0 Dependencies and Assumptions"));
  children.push(p("Delivery of the above scope assumes the following. Where these are not met, timelines and deliverables may be affected.", { spacingAfter: 80 }));
  children.push(...bullets([
    "The " + role + " provides written specifications for all credit policy, rules, eligibility criteria, scoring logic, thresholds, document checklists, and approval hierarchies to be configured.",
    "The " + role + " provisions and maintains the hosting environment (cloud, storage, network, firewalls) and grants Mannjal the access required for deployment and support.",
    "The " + role + " arranges all third-party services (bureau, KYC, eSign, eNACH, AA, payment, and similar) under its own contracts and credentials, and confirms their availability.",
    "Integrations are subject to provider availability, credentials, approvals, commercial arrangements, and technical feasibility. The deliverable integration set is confirmed in a mutually agreed integration plan.",
    "The " + role + " provides timely access to authorized stakeholders, test data, sign-offs, and approvals at each stage.",
    "Partner readiness (BC partners, sourcing partners, LSPs) for onboarding and data exchange is a shared responsibility, with partner obligations owned by the " + role + " and its partners.",
    "Document templates, branding, and regulatory wording are provided and approved by the " + role + ".",
  ], cfg));

  children.push(h1("10.0 Change Control and Acceptance"));
  children.push(p("Change Control. Any requirement outside the agreed scope, integration plan, or configured report set is treated as a change request. Change requests will be documented, assessed for effort and impact, and proceed only on mutual written agreement. Commercial impact, if any, is handled under the separate engagement terms."));
  children.push(p("Acceptance. Configuration and workflow deliverables are subject to the " + role + "'s review and written sign-off against the agreed specifications. Stage-wise acceptance criteria, where required, will be mutually agreed before the relevant build commences."));

  children.push(h1("11.0 Role Boundary and Regulatory Position"));
  children.push(...bullets([
    "The " + role + " retains full control over credit policy, underwriting standards, approval authority, lending decisions, and all applicable regulatory obligations.",
    "Mannjal acts solely as a technology, workflow-orchestration, and middleware provider, and, where expressly agreed, as a provider of defined operational support or outsourced servicing.",
    "Any operational support or outsourced servicing performed by Mannjal is carried out only per the agreed scope, the " + role + "'s documented instructions, and applicable access controls.",
    "Mannjal does not take credit decisions, exercise underwriting discretion, own lending policy, act as lender, or assume regulated-entity obligations.",
    "The platform applies the " + role + "'s configured rules to data. It does not independently interpret borrower data for the purpose of credit approval.",
    "Mannjal does not guarantee approvals, disbursals, collections, recoveries, or portfolio outcomes.",
    "Third-party integrations are subject to provider availability, access approvals, technical feasibility, and applicable commercial arrangements.",
    "Nothing in this Scope of Work shall be construed as delegating lending or credit decision-making authority to Mannjal.",
  ], cfg));

  children.push(h1("12.0 Acceptance and Sign-off"));
  children.push(p("This Scope of Work is agreed and accepted by the authorized signatories of the parties below, subject to and read together with the engagement letter or master agreement executed between the parties.", { spacingAfter: 160 }));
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
build(cfg, outPath || "Mannjal_Scope_of_Work.docx").then(() => console.log("Written:", outPath));
