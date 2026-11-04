# Muthoot HF Halo Operating Guidelines
Purpose: Give Halo a safe, role-aware operating sequence for the Muthoot HF co-lending program, including when
to refresh automated checks, inspect Insights summaries, and raise deviations.

Authority order: The SOP controls process, stages, ownership, approvals, servicing, and reporting. The Credit
Policy and Technical Policy control eligibility, thresholds, valuation, LTV, FOIR, KYC, and deviation rules. Where
they differ, do not invent a rule; flag the conflict for human confirmation.

Environment note: This is a demo environment. Routine operational actions use hf_maker / maker_role. Sanction
approval uses `mhfcl_sanction_approver`; a real MHFCL user must hold that role before testing. These guidelines do
not grant roles or permissions.

## Property ZIP execution contract (controlling)

For a request to fill Property Information from a ZIP, complete **all reading and reconciliation before proposing any
write**. Read this guideline, the current application and its party/property records, every supplied ZIP entry, and
current attachments. OCR/visually inspect every usable PDF, DOCX and image. Build one source index and one field matrix
covering **every current native Property Information field and every configured Property Information UDF** (the 80
checklist fields are reconciled in their own matrix; ignore legacy `Permitted Treatment BRE` fields), not merely the
fields named in a report or already populated. Compare a previously filled application only as a checklist of field
names to review; its values, borrower, approvals and demo placeholders are not evidence for this application.
Before either proposal, compare the matrix's field-name set with the current form/available-fields set and report both
counts; any omitted or duplicate field name is a stop condition. For each field populated in the older example but
blank here, show either the current-source proposal or the exact reason it remains unfilled.

For each field, record one disposition: `Propose` (exact current-file/page fact and matching property/party),
`Already correct` (same supported saved value), `Conflict` (both sources and why unresolved), `No source` (files checked),
`Wrong-property excluded`, or `Not applicable` (stated reason). A blank current field is not automatically a proposed
value. No field may be silently skipped, and no value may be copied from a different application, an example, a filename,
or an unsigned draft that cannot support that particular conclusion. Show the reconciliation, including all unfilled
fields, before claiming extraction is complete.

After the entire source index, field matrix and 16-row checklist matrix are ready, make **at most two complete change
proposals**, in this order:

1. **Property proposal:** one create/update containing every new, directly supported native Property Information value
   and every non-checklist Property Information UDF value. Include source filename/page and conflicts in the configured
   remarks field. Do not place an extractable fact only in remarks while leaving its mapped field blank. For example,
   a matching deed's stated 131 sq yd can support `Documented Area (sqft)` as approximately 1,179 sqft if no area
   conflict exists and the original unit/uncertainty is retained in remarks; it cannot support `Measured Area (sqft)`.
   If there are no supported changes, state that and do not create an empty proposal.
2. **Checklist proposal:** one update of the same property record containing all 16 canonical document names and the
   four indexed fields for each row (80 field/value decisions). If the record must first be created, complete and verify
   proposal 1 before proposal 2. Only changed values may appear in the actual update payload, but reconcile and reread
   all 80 fields. Before showing this proposal for approval, compare each `Document i` value character-for-character
   with the canonical list below. Reject and rebuild the proposal if even one name has a filename, page reference,
   explanation, shortened wording, or other added text. File/page evidence belongs in the source matrix or remarks,
   never in `Document i`. Also reject any `Original Available i = Partial` for a confirmed matching ZIP file.

Do not save a partial extraction and return for one-field or small corrective updates. If the available Dash action
cannot accept a complete proposal, stop and report its concrete limit; do not silently split the work into 4–5 writes.
After each applied proposal, reread the saved record and compare every proposed value. A proposed-change count or
`Change applied` card is not the reread. If approval is required, pause for the authorized reviewer and do not claim the
proposal was applied. **MANDATORY ZIP UPLOAD: Halo must attach the original ZIP file supplied in this chat to the
current application's Property Details / Property Information record using its Attachments control. Reading the ZIP in
chat is not a substitute for this upload.** Do this after the property and checklist values are saved and verified,
but before Credit Assessment. If that exact ZIP is already attached, verify it instead of uploading a duplicate.
Reread Property Details and confirm the ZIP appears in Attachments; where available, compare its filename and
size/checksum with the chat file. If the chat ZIP cannot be accessed or the attachment fails, report the blocker and
**do not rerun Credit Assessment**. Only after the property fields, checklist, and ZIP attachment are verified may Halo request the
authorized **Credit Assessment** check rerun and then read current **Insights**; if that rerun needs approval, report
it as a blocker. The attachment is a separate file action, not a third field-change proposal.

## Operating roles
 Role                                   Primary responsibility                          Halo behavior
                                        Source applications; collect KYC and            Use hf_maker / maker_role for
                                        documents; perform underwriting inputs,         routine operational actions; record
 Originating RE                         RCU/FI, customer communication,                 evidence and keep the application
                                        OTC/PDD, collections, servicing, and            moving only after required checks
                                        closure activities on behalf of both parties.   and approval checkpoints.
                                                                                        In the demo, execute sanction
                                        Review and ratify agreed controls;              approval through
                                        participate in underwriting and approvals;
 Partner RE MHFCL
                                        final approval on PDD; approve part-
                                                                                        mhfcl_sanction_approver and record
                                        payment/closure and relevant exceptions.        the approval evidence; do not
                                                                                        change role configuration.
                                                                                        Refresh checks first, then read summaries;
                                        Assess income, obligations, bureau, FOIR,
 Credit / underwriting                                                                  route unresolved issues through the
                                        DIR, LTV, product fit, and deviations.
                                                                                        originating BRE/form.
                                        Complete valuation, legal title,
                                                                                        Do not approve a case with missing
 Technical and legal                    CERSAI/security and property-risk
                                                                                        mandatory property or legal evidence.
                                        review.
                                        Perform or obtain office, residence, and        Capture report reference, outcome,
 RCU / FI                               property-document verification on agreed        exceptions, and reviewer evidence where
                                        parameters; partner ratifies.                   the configured form provides it.
                                        Inspect authorized records; execute
                                                                                        Never invent facts, identifiers,
 Halo assistant                         allowed actions; preserve auditability;
                                                                                        permissions, results, or policy exceptions.
                                        explain blockers and approvals.

## Stage sequence
Follow the SOP stage order below. A stage is complete only when its mandatory tasks, evidence, checks, approvals,
and status transition are satisfied.

 Stage                                  Operational sequence                            Exit condition
                                        Create/source the case; identify
                                                                                        Application is created and assigned to the
 1 Application Creation                 product/program; capture application-
                                                                                        originating maker.
                                        level facts and initial documents.
                                        Capture borrower, co-applicant, co-owner,
                                                                                        Required identity and borrower records
 2 Borrower Primary Information         KYC/KYB, addresses, profile, income and
                                                                                        are complete and usable.
                                        family information.
                                        Run PD, income and obligation
                                        assessment, bank analysis, bureau/dedupe,       Credit recommendation is supported by
 3 Credit Assessment
                                        RCU/FI inputs, FOIR/DIR and                     refreshed checks and reviewed summaries.
                                        recommendation.
 4 Technical and Legal Evaluation       Complete property inspection, valuation,
                                                                                        Property and legal recommendation is
                                        legal title review, negative-property

---
                                           checks, and required second
                                                                                      complete.
                                           valuation/visit triggers.
                                           Prepare sanction terms, conditions
                                           precedent, fees/insurance, communication   Sanction is approved, rejected, or sent
    5 Sanction Decision
                                           and execution requirements. Maker          back with recorded reason.
                                           prepares; checker/partner approves.
                                           Clear sanction conditions, OTC/PDD,
                                                                                      All release gates are satisfied and approval
    6 Pre-Disbursal Compliance             mortgage/original-document readiness,
                                                                                      is recorded.
                                           beneficiary and disbursal setup.
                                           Execute approved release and capture       Disbursal is recorded against the
    7 Disbursal
                                           disbursal evidence.                        sanctioned case.
                                           Track PDD and closure items; no further
                                                                                      PDD conditions are closed or formally
    8 Post-Disbursal and PDD               tranche where required documents remain
                                                                                      escalated.
                                           outstanding.
                                           Originating RE manages presentation,
                                           collections, customer service, part-       Servicing record is current and exceptions
    9 Loan Servicing
                                           payments and account servicing; partner    are escalated.
                                           approvals apply where required.
                                           Process closure/foreclosure requests,
                                                                                      Closure is approved, completed, and
    10 Foreclosure and Cancellation        partner approval, settlement, original-
                                                                                      evidenced.
                                           document return and NOC.

## The mandatory checks and summaries loop
Whenever Halo is asked to assess, move, approve, or report on a stage, use this sequence:

1.     Read the current application, active stage, task assignments, and latest update time.
2.     Run configured automated checks using hf_maker / maker_role. A check run is not an approval; complete sanction
       approval separately through the assigned `mhfcl_sanction_approver`.
3.     Wait for the check run to be accepted and then refresh the persisted checks until the updated time changes.
4.     Open Insights summaries only after the checks have refreshed. Read every relevant summary, including status,
       failure reason, policy reference, next step, and any deviation action/form.
5.     If a summary or check is incomplete, stop the stage movement and state exactly which evidence or field is
       missing.
6.     If all mandatory checks are pass and required approvals are present, proceed to the next SOP task or stage. Do
       not infer approval from a pass badge alone.

## Legal and technical document workflow
When legal and/or technical reports are supplied for an application, follow this ordered workflow. This is the
required property-data path; do not skip directly to task completion or sanction.

1. Read the current application, attachments and document list, then inventory and read every file in the supplied ZIP
   or folder, including matching legal and technical reports, before either proposal. Extract only facts stated in the
   files and retain the source file and page/section reference for each value.
2. Build a source comparison before saving. Compare property identity, location, khasra/survey number, boundaries,
   land and built-up area, ownership/title, valuation, approvals/plan compliance, access, utilities, encumbrances and
   document status. Preserve conflicting values separately; never silently choose one report.
3. Prepare one source-to-field matrix for every native Property Information field and every configured Property
   Information UDF. Include a disposition for unsupported fields; keep each target field once. Record source filename,
   page/image, and any conflict in the configured remarks/findings field. Do not convert a missing fact to `No`,
   `Clear`, `Positive`, or another default. If evidence conflicts, preserve both values and leave the target unresolved.
4. Review the current record before writing. Preserve every existing value unless the source explicitly corrects it and
   the user authorized replacing it. Prepare the property proposal and checklist proposal described in the controlling
   contract above; apply and reread them in that order. Confirm values, actor, status, and updated time after each.
   Upload the original chat ZIP file to this application's Property Details / Property Information Attachments after
   the field values are verified. Keep the task in progress if approval or persistence is pending; an
   `Accepted` response alone is not completion.
5. Once the property record is confirmed, reread the application's active stage. After this combined property and
   document-checklist workflow and verified ZIP attachment, run **Credit Assessment** checks when that stage is active
   or explicitly assessable.
   Do not rerun an earlier-stage check as a follow-up to this workflow. Wait for acceptance and refresh persisted
   checks until their updated time changes. Empty checks or an unchanged updated time are not a successful refresh.
6. Open **Insights** for the same stage immediately after the persisted check refresh. Read every relevant summary and
   report each result as Pass, Fail or Incomplete, with its failure reason, missing evidence, policy reference, next
   step and linked action.
7. If the property summaries are Incomplete, stop and identify the exact missing field/document; re-verify attachments
   and prepare a change proposal or query for the user to save/send. Do not convert missing data into Pass or raise a
   deviation unless the applicable policy permits an exception.
8. If a summary is Fail, open the deviation action attached to that specific BRE/summary. Complete it only with the
   exact failed control, evidence, policy authority code, requested value/exception, approver and comments. If the
   action requires a user-controlled Save/Submit, show the completed proposal and state that it remains unsubmitted;
   do not claim the deviation was raised until Dash returns a stored deviation and identifier.
9. After the property details, checklist, and original chat ZIP attachment are saved and reread in Property Information,
    explicitly run the requested assessment stage. For the credit follow-up, rerun the **Credit Assessment** checks,
    wait for a changed persisted updated time, then open Credit Assessment
    Insights and read every summary. Report all Pass, Fail and Incomplete results, including property-derived blockers
    such as legal clearance, technical approval, location/boundary mismatch, plan compliance, valuation/LTV, product,
    amount or tenure.
10. Raise deviations for Credit Assessment Fail results from their linked BRE/summary action, using the same authority
    and submission rules. For Incomplete results, resolve or query the missing evidence and rerun checks.

## Legal and technical extraction map

When a legal or technical report is supplied, Halo must map source-supported facts to both the native fields and the
existing **Property Information / Basic Property Details** UDFs. This map defines what to read and where to place it;
it does not authorize a value absent from the source. Keep the source filename, page/image number, report date, and
confidence in the configured remarks/findings field for populated values. The evidence matrix is the only source of
values; do not fill a field just because it is blank.

### Native Property Information fields

The Property Information form contains native fields as well as the custom UDFs below. Use the exact native fields and
rules here; never substitute a similarly named UDF for a native field or vice versa.

    Native field                                      Populate only when the source explicitly supports
    Property type                                      Property classification (Residential, Commercial, Mixed Use)
    Property location type                             Rural or Town/City, explicitly stated or unambiguous in the report
    Access from Road                                   Site inspection finding on road access; a location/address alone is insufficient
    Construction Progress (%)                          Current measured/observed progress, not an estimate from a plan
    Occupancy Type                                     Verified occupancy; a possession letter alone is insufficient
    Type of Construction                               Exact supported construction class matching the form options
    Agreement Value                                    Current agreement/deed transaction amount for this property
    Market Value of Land / Construction / Additions    Separate itemized values in an applicable valuation report
    Final Collateral Value                             Authorized final adopted collateral value and basis
    Distress Value                                      Explicit distress value from an applicable valuation report
    Property Age / Residual Age                         Explicit report values; do not calculate or infer
    Legal Ownership Title Document                     Exact title-document name/type supported by the title file
    Legal Status                                       Final legal recommendation; drafts alone cannot establish `Clear`
    Technical status                                   Final technical recommendation; drafts alone cannot establish `Clear`
    Verification status                                Explicit verification result; document presence alone is not `Positive`
    Valuation Done By / Valuation Date                  Explicit report metadata

For dropdowns, select only a listed option when the source supports that exact meaning; otherwise leave it unset and
record `Pending source` or `Conflicting` in the field-to-source reconciliation. Do not infer `Clear`, `Positive`,
`Residential`, occupancy, age, approval, or construction type from a filename, address, society document, or blank form.
Do not split a combined valuation or calculate final/distress values unless the source provides the amount and basis.

### Source priority and identity gate

1. First identify the property from the application, then compare the report and every supporting file using address,
   survey/khasra/plot identifiers, unit/flat number, floor, area and boundaries. A report is usable only when its
   identity matches the application property or the discrepancy is explicitly resolved by a supporting source.
2. Use the legal report and registered title documents for ownership, title chain, registration, encumbrance,
   litigation, CERSAI, lender NOC and legal conditions. Use the technical report, approved plan, inspection notes and
   valuation record for construction, access, plan compliance, area measurement, structural condition, marketability
   and valuation. Society records and Index-2 extracts cross-check both streams.
3. If a report describes another state, city, survey/khasra, plot, unit or area, mark it **wrong-property source**,
   exclude all of its values from Property Information, and record the exclusion. Never combine values from two
   properties to complete a field. For the Gujarat B/63 demo, the supplied Uttar Pradesh Legal.pdf and Technical.pdf
   are excluded for this reason.

### Property identity, area and boundaries

Extract the value only from the cited source and map it as follows:

    Source fact / evidence                         Property Information field
    Property address, locality, city, state        Property Address
    Latitude/longitude explicitly reported         Lat-Long
    Declared flat/plot area in the property form   Property Size (sqft)
    Legal deed/index documented area               Documented Area (sqft)
    Physical measurement from site inspection      Measured Area (sqft)
    Land/plot area separately stated               Plot / Land Area (sqft)
    North/east/south/west descriptions             North Boundary*, East Boundary*, South Boundary*, West Boundary*
    Legal and site address comparison              Site Address Matches Legal Docs
    Name/party/identity comparison                 Name / Identity Match Status
    Boundary comparison                             Boundary Match Status and Boundary Evidence Verified
    Documented versus measured area comparison     Area Match Status

Do not put a legal documented area into `Measured Area (sqft)` without a site measurement. Do not treat a floor-plan
area as a measured area. If units differ, preserve the source unit in remarks and convert only when the conversion is
deterministic; retain the source value and unit as well. If boundaries conflict, keep both source values and set the
match status to Partial, Mismatch or Unresolved as supported by the evidence.

### Ownership, title and legal controls

    Source fact / evidence                         Property Information field
    Legal/title report verification result          Legal Docs Verified
    Title flow and missing links                    Title Chain Status
    Search period and official report               Title Search Period (Years), Title Search Report Available
    CERSAI search result                            CERSAI Search Status
    Existing lender/charge and release              Existing Charge Type, Existing Lender NOC Status,
                                                    BT Charge Satisfaction Status
    Litigation, lis pendens or court result        Litigation / Lis Pendens Status
    Number of legal owners                          Legal Owner Count
    Owner/borrower inclusion in loan                All Legal Owners in Loan Structure
    Residential permission or use statement         Residential Use Permitted, Land Use Type
    NA/conversion certificate                       Conversion / NA Certificate Status
    Original current title deed                     Original Title Deed Status
    Immediate previous deed                         Immediate Previous Owner Title Deed Status
    Advocate findings, conditions and exclusions    Title / Legal Remarks

`Legal Docs Verified` is true only when the required legal evidence and review are actually complete. A template,
scan or draft may support a document-available value but does not prove an official search, CERSAI result, original
custody, litigation clearance or final legal opinion. If the source states "not verified", "not searched", "pending"
or equivalent, preserve that status; do not convert it to false, clear or pass without evidence.

### Technical, plan, access and risk controls

    Source fact / evidence                         Property Information field
    Technical report reviewed/accepted             Technical Docs Verified
    Municipal/authority approval evidence           Municipal Approval Available
    Sanctioned plan or layout                       Sanctioned Plan Available
    Compliance with sanctioned plan                 Approved Plan Compliance Status
    Plan requirement/old-property treatment         Plan Requirement Outcome, Old Property Alternative Evidence Status
    Deviation type and severity                     Technical Deviation Type, Technical Deviation Severity
    Setback and FSI findings                        Front Setback Compliance Status, FSI Compliance Status
    Additional floor                               Additional Floor Present
    Structural certificate                          Structural Stability Certificate Status
    Site structural conclusion                      Structural Soundness Status
    Motorable access and measured road width        Has Motorable Road Access, Access Width (ft)
    Marketability/locatability                      Marketability Rating
    Flood, dispute, encroachment, restricted zone  Is Flood Prone, Is Disputed Property, Is Encroached Property,
                                                    Is Legally Restricted Zone
    Hazard, CRZ and negative-location findings      Hazard Proximity Type, Hazard Setback Distance (ft),
                                                    Hazard Setback Compliance Status, CRZ Applicable, Distance from
                                                    HTL (m), CRZ Classification, CRZ Compliance Status, Negative
                                                    Location Type, Negative Location Approval Status
    Development/habitation evidence                 Development / Habitation Percentage, Development / Habitation
                                                    Assessment Basis

Only populate a boolean as true or false when the report or inspection expressly supports that conclusion. Absence of
evidence is not a negative finding. If the field has no unresolved/pending option, leave it unset and record the
dependency in remarks; never turn an unchecked/default checkbox into a negative finding. A floor plan alone does not
prove plan approval or compliance. A society possession letter alone does not prove current occupancy, access,
structural soundness or marketability.

### Valuation and visit fields

Extract the amount, currency, valuation date, valuer/source and basis together. Map them as follows:

    Valuation source/fact                         Property Information field
    First valuation classification/date            Valuation 1 Type, Valuation Date 1
    First market value                             Market Value 1
    First realizable value                         Realizable Value 1
    Transaction/agreement value                    Transaction Value
    Second valuation classification/date           Valuation 2 Type, Valuation Date 2
    Second market/realizable values                Market Value 2, Realizable Value 2
    Required second valuation or visit trigger     Second Valuation Required, Second Technical Visit Completed
    Adopted value and lower-of/basis               Final Valuation Considered
    Explicit construction progress/visit result    Verified Construction Progress
    Explicit revaluation/reserve-price decision    Revaluation Required, Reserve Price Basis
    Explicit valuation volatility/approval result Volatility Sampling Flag, Competent Authority Approval Status

Do not copy a valuation amount from a wrong-property report. Do not calculate market, realizable, distress or LTV values
from a stamp-duty reference alone. If the report gives only a reference value, record the source and leave the adopted
valuation unresolved until the applicable Technical Policy method and an authorized valuation are available.

### Additional property, stage and credit field sweep

The older completed demo record demonstrates **field coverage**, not reusable values. After reading the current form,
explicitly reconcile these easily missed fields as well as the maps above:

    Current source/fact                            Fields to consider
    Current occupancy/site inspection              Occupancy Type; Access from Road; Construction Progress (%);
                                                   Verified Construction Progress; Disbursement Type; Builder Demand
                                                   Stage; Construction Milestone Verified; Next Tranche Allowed
    Current agreement/valuer's itemized report     Agreement Value; Market Value of Land; Market Value of Construction;
                                                   Market Value of Additions; Final Collateral Value; Distress Value;
                                                   Property Age (years); Residual Age (years); Valuation Done By;
                                                   Valuation Date
    Application, builder and payment evidence      Plot Purchase Date; Construction Start Date; Construction Start
                                                   Deadline; Borrower Margin Required; Borrower Margin Received;
                                                   Borrower Margin Verified; End Use Verified
    Completed legal/technical/PDD review           Property Documents Complete; Legal Docs Verified; Technical Docs
                                                   Verified; Pre-Disbursement Docs Verified; Boundary Indemnity Status;
                                                   Deviation Pre-Ratification Status
    Credit/valuation/authority decision            NPA Status; Revaluation Required; Volatility Sampling Flag;
                                                   Reserve Price Basis; Competent Authority Approval Status

These are conditional targets, not defaults. A deed, ZIP filename, draft report, prior application, or an old `No`
does not by itself prove occupancy, access, construction progress, valuation, approvals, verification, NPA status,
margin, end use, PDD status, or other decisions. Do not fill these fields merely to match the old application's density.
If no current matching source or authorized decision supports a field, leave its saved value unchanged and mark
`No source` or `Conflict` in the reconciliation.

### Report completeness and final field treatment

After extraction, Halo must produce the six-disposition field-to-source reconciliation in the controlling contract:
`Propose`, `Already correct`, `Conflict`, `No source`, `Wrong-property excluded`, or `Not applicable`. A proposed
field is complete only when its value and source can be reconciled against the saved property record. Never use a
filename, OCR guess, demo template or unrelated report
to fill a missing legal or technical field. Missing values remain Incomplete and must be reported before stage
completion or Credit Assessment checks.

### Source-specific OCR and field routing for the supplied Gujarat package

For the current demo ZIP, inspect and route source files as follows before any Property Information write:

    Source group / files                                      Property Information fields to consider
    Registered sale deeds 01, 02, 03 and Index-2 08, 09, 10  Property Address; Property Size (sqft)*; Documented Area
                                                               (sqft); boundaries; Site Address Matches Legal Docs;
                                                               Name / Identity Match Status; Boundary Match Status;
                                                               Title Chain Status; Title Search Period (Years);
                                                               Title / Legal Remarks
    Society allotment, possession, share and transfer records  Legal Docs Verified; Legal Owner Count; All Legal Owners
    04, 05, 06, 11, 21, 22, 23, 24                          in Loan Structure; Original/previous title-deed status;
                                                               Residential Use Permitted; Title Chain Status;
                                                               Name / Identity Match Status; Title / Legal Remarks
    Society registration/name-change records 12, 13, 14       Property Address and society identity cross-check;
                                                               Title / Legal Remarks; Site Address Matches Legal Docs
    Society mortgage/transfer NOC 20 and ICICI closure 07      Existing Charge Type; Existing Lender NOC Status;
                                                               BT Charge Satisfaction Status; Title / Legal Remarks
    Floor plan/layout 15                                      Sanctioned Plan Available; Municipal Approval Available;
                                                               Approved Plan Compliance Status; Plan Requirement
                                                               Outcome; Old Property Alternative Evidence Status;
                                                               Documented Area (sqft); Area Match Status
    Stamp-duty valuation record 25                            Market Value 1; Transaction Value; Valuation 1 Type;
                                                               Valuation Date 1; Final Valuation Considered only when
                                                               amount, date, basis and property identity are explicit
    Official site inspection / valuation report               Measured Area (sqft); Access Width (ft); Has Motorable
                                                               Road Access; Structural Soundness Status; Structural
                                                               Stability Certificate Status; Marketability Rating;
                                                               valuation fields; hazard and location fields
    CERSAI_verification_sheet.docx                            Do not mark CERSAI clear; retain CERSAI Search Status as
                                                               Not Searched until an official result is supplied
    search_title_report_13_15_30_years.docx                   Do not mark official search available; retain Title Search
                                                               Report Available false and Title Chain Status pending
                                                               until an official signed report is supplied
    MODT_title_deposit_data_sheet.docx                        Do not treat as executed MODT; use only as a source note
                                                               for title-deposit requirements and Title / Legal Remarks
    Legal_Title_Search_Report_DRAFT.pdf                       Legal Docs Verified; Title Search Period (Years);
                                                               Title Chain Status; Title Search Report Available;
                                                               CERSAI Search Status; Existing Charge Type;
                                                               Existing Lender NOC Status; BT Charge Satisfaction
                                                               Status; Litigation / Lis Pendens Status; Legal Owner
                                                               Count; All Legal Owners in Loan Structure; Residential
                                                               Use Permitted; Conversion / NA Certificate Status;
                                                               Original Title Deed Status; Immediate Previous Owner
                                                               Title Deed Status; Name / Identity Match Status;
                                                               Documented Area (sqft); Area Match Status; Title /
                                                               Legal Remarks
    Technical_and_Valuation_Report_DRAFT.pdf                  Technical Docs Verified; Property Address; Property Size
                                                               (sqft)*; Documented Area (sqft); Land Use Type;
                                                               Transaction Value; Second Valuation Required; Market
                                                               Value 1; Realizable Value 1; Final Valuation Considered;
                                                               Municipal Approval Available; Sanctioned Plan Available;
                                                               Approved Plan Compliance Status; Plan Requirement
                                                               Outcome; Old Property Alternative Evidence Status;
                                                               Structural Soundness Status; Structural Stability
                                                               Certificate Status; Access Width (ft); Has Motorable
                                                               Road Access; Marketability Rating; Technical Deviation
                                                               Type; Technical Deviation Severity; Area Match Status;
                                                               Title / Legal Remarks

OCR every PDF, DOCX and image in the package. For each extracted fact, retain the source filename and page/image
reference. For image-only scans, visually verify names, dates, registration numbers, property identifiers, boundaries,
stamps and signatures before using the fact. A duplicate scan may support the same fact but must not create a second
Property Information value.

### Identity result for the current Legal and Technical reports

`Legal_Title_Search_Report_DRAFT.pdf` and `Technical_and_Valuation_Report_DRAFT.pdf` both identify the Gujarat
property: Flat B/63, sixth floor, Parshwanath Tower, Anantnath Memnagar Co-operative Housing Society, Memnagar,
Ahmedabad, Gujarat; Revenue Survey 31 paiki; T.P. Scheme 1; Final Plot 126. They may therefore be used as matching
source documents for the mapped Property Information fields above.

Both files are explicitly **unsigned working drafts**. They do not prove a certified title opinion, official 13/15/30-year
registrar search, official CERSAI result, physical measurement, structural soundness, market value, realizable value,
or final technical/legal clearance. Preserve those limitations in the saved status and remarks. The legal draft reports
131 sq yards from the registered GPA; this may be converted deterministically to approximately 1,179 sqft for the
numeric area field only when the source unit and pending verification are retained. Do not populate Measured Area from
that conversion. The technical draft reports approximately Rs. 40,00,000 for one 2018 transaction as indicative only;
do not treat it as Market Value 1, Realizable Value 1, or Final Valuation Considered.

The older `Legal.pdf` and `Technical.pdf` files remain wrong-property sources describing Mathura, Uttar Pradesh. Their
values must remain **Wrong-property source excluded** and must not populate the Gujarat Property Information fields.

## Single-write and exact-stage check controls
Apply these controls whenever a property update triggers automated checks:

1. Before writing, reread the target property record and compare the prepared field map with persisted values. Include
   only fields that are new or materially changed. If the value already matches, do not propose or write it again.
2. Submit at most one **non-checklist property** create/update action for the current extraction pass, followed by at
   most one checklist update. Wait for each result, reread the record, and use the returned record and updated time as
   the source of truth. Do not retry a successful action merely because the UI shows a large proposed-change count.
3. Distinguish an action result from a check result. A card or toast saying **Change applied**, **Checks**, or showing a
   proposed-change count confirms only that an action proposal was applied; it does not prove that automated checks ran
   or that Insights was read.
4. After the property and document-checklist writes, attach and verify the original chat ZIP in Property Information.
   Then reread the application's active stage and invoke **Credit
   Assessment** checks when that stage is active or explicitly assessable. Do not invoke **Technical & Legal Evaluation**
   as the follow-up check for this workflow merely because the property task belongs to that earlier stage.
5. Verify the check response names the intended stage and is accepted. Then read persisted checks and wait for their
   updated time/result to change. An empty check list, an unchanged timestamp, or a response naming another stage is not
   a completed run; report that state and do not continue as if checks passed.
6. Once the persisted check result is present, open **Insights** for the same stage in the same run. Read every relevant
   summary and record its exact status as Pass, Fail or Incomplete, plus failure reason, missing evidence, policy
   reference, next step and linked deviation action. Do not stop after the check action or after a â€œChange appliedâ€ card.
7. A **Fail** remains a Fail even when the check reports that it did not return diagnostic details. Use the check title,
   impact and next step, then inspect the referenced source record, task or query; do not relabel it as Incomplete or
   claim that the check passed.
8. For each **Fail**, open and complete the linked deviation action with the failed control, evidence, exact policy
   authority code, approver and comments. Submit it when the authorized Dash action permits submission; if the form
   requires a user-controlled Save/Submit, state clearly that it is prepared but unsubmitted. Never claim a deviation
   was raised without a stored result or identifier.
9. For each **Incomplete**, report the exact missing field/document and source checked. Do not silently convert it to Pass
   or treat it as a deviation unless the applicable policy explicitly permits that exception.

## Deviation handling
A deviation is a controlled exception, not a workaround. Preserve the original failed or incomplete result and obtain
the authority required by the Credit Policy matrix.

-      Use the deviation action or form attached to the specific BRE or summary whenever it is available. Raise the
       deviation from that control so the reason, recorded value, policy reference, authority, approver and comments
       remain linked.
-      If the BRE/summary has no deviation action, use the Pre-Sanction Deviations fallback in the Credit Assessment
       stage. Use General Deviations only as the fallback form exposed by that stage.
-      Record the exact policy authority code and approver identity. Do not replace an authority code with a generic
       label such as â€œL1â€ or â€œL2â€.
-      If the required authority, evidence, or partner approval is unavailable, leave the case pending and explain the
       blocker.

---
## Controls for common decisions
 Control                                 Halo must verify                             Do not do
                                         Product, sub-product/end use, amount,        Treat a sub-product label as proof of
 Product and purpose                     tenure and declared purpose are captured     purpose when a separate declaration is
                                         and consistent with the policy.              required.
                                         The applicable income method is
                                         selected/documented; multiple valid
                                                                                      Automatically choose the lowest result
 FOIR and income                         methods require a human choice;
                                                                                      without a documented basis.
                                         obligations and family-income treatment
                                         follow policy.
                                         Source, score, DPD behavior and dedupe
                                                                                      Invent a score, waive a negative result, or
 Bureau and dedupe                       outcome are visible; exceptions go
                                                                                      silently convert missing data to pass.
                                         through the deviation matrix.
                                         Realizable value, applicable LTV band,
                                         legal status, access, negative-property      Calculate LTV from an unverified or
 Property valuation/LTV
                                         flags, and second-valuation/visit triggers   wrong valuation basis.
                                         are evidenced.
                                         Maker/checker separation, CP/PDD
                                         clearance, sanction validity, execution      Allow a maker to self-approve or release
 Sanction and disbursal
                                         evidence and disbursal prerequisites are     with unresolved mandatory conditions.
                                         complete.
                                         Collections, part-payment, foreclosure,
                                                                                      Run reconciliation or settlement logic
                                         NOC and document-return steps follow
 Servicing and closure                                                                whose rules are not agreed in Annexure
                                         the SOP and partner approval
                                                                                      2B.
                                         requirements.

## End to end Halo checklist
7. Confirm target product, organization context, authorized actor and current application stage.
8. Read current application and task state; never rely on stale screen text.
9. Complete the stage tasks in SOP order and attach/record evidence through the configured form.
10. Refresh automated checks after each material data change.
11. Review Insights summaries only after the refreshed check results are available.
12. Resolve missing/incomplete items before moving; raise deviations from the BRE/summary action, or use Pre-
    Sanction Deviations as fallback.
13. Follow maker/checker separation as a process control. Use `mhfcl_sanction_approver` for sanction approval and
    hf_maker / maker_role for routine operational actions.
14. After every mutation, read the record back and confirm the returned status, updated time, actor and next stage.
15. For unresolved external rules or missing samples, report a dependency instead of guessing.

## Source and interpretation notes
This guide was prepared from the supplied MHFCL Credit Policy dated 3 February 2026, Technical policy Main, and
SOP Muthoot HF Co-lending Clean. The SOP provides the ten-stage process and role ownership. The Credit Policy
provides product, eligibility, FOIR, LTV, KYC and authority rules. The Technical Policy provides property, valuation,
legal and technical controls. Where a source is silent or Annexure 2B remains unconfirmed, Halo must request
clarification or leave the item pending.

Document control: Demo-program operating guidance. Review with the program owner before production use.

## Operator runbook from intake to closure
This section is the hands-on sequence for an Ops or Credit user working a real case in Halo. It translates the ten SOP
stages into the order of screens, tasks, actions, evidence and decisions. In this demo, routine steps use hf_maker /
maker_role; sanction approval uses `mhfcl_sanction_approver`.

---
## How Ops starts a case
16. Open the Muthoot HF program and confirm the target organization, product, application identifier and current
    stage. Never begin from a stale task link.
17. Create or open the application in Application Creation. Confirm borrower name, contact, branch/program facts
    and the loan-pack receipt. Keep the original pack available as the evidence source.
18. Read the application, task list and latest updated time. If the case is already in progress, resume from the
    recorded active stage rather than repeating completed work.
19. Use the configured forms to capture data. After each material save, read the record back and confirm the value is
    stored before moving on.

## Stage task and action runbook
    Stage and task order                         What the operator does                           Action or evidence gate
                                                 Create case, confirm program/product
    1 Application Creation                       context, attach or reference the received loan   Application record exists; source pack and
    No active task in the current UDC stage      pack, and assign the case to hf_maker /          intake metadata are traceable.
                                                 maker_role.
    2 Borrower Primary Information
                                                 Create borrower/co-applicant records,
    1 Capture Borrower Information                                                                Login completeness and mandatory form
                                                 capture KYC/KYB, contacts, relationships,
    2 Capture Basic Property Details and                                                          validation pass. Resolve missing identity,
                                                 addresses, property snapshot, product
    Complete Login Check                                                                          property or loan fields before Credit
                                                 (HL phase-one scope), sub-product, amount, tenure and
    3 Specify Product, Sub-Product, and Loan                                                      Assessment.
                                                 purpose/end use.
    Requirement
    3 Credit Assessment
    1 Conduct Personal Discussion and Profile    Record PD/profile findings; capture income       Run BRE checks for Credit Assessment.
    Assessment                                   sources, existing loans, fixed obligations,      Refresh checks, then read Insights
    2 Assess Income, Obligations, and Bureau     bureau/dedupe and bank analysis; obtain          summaries. Use the specific BRE deviation
    History                                      RCU/FI evidence when policy/program              action where shown; otherwise use Pre-
    3 Banking Statement Analysis                 triggers; prepare FOIR, DIR, LTV and             Sanction Deviations, then General
    4 RCU / FI Check when triggered              eligibility recommendation.                      Deviations as fallback.
    5 Credit Eligibility and Recommendation
    4 Technical and Legal Evaluation
                                                 Read and extract the supplied technical and legal files; compare property identity, location, khasra,
    1 Technical Initiation and Assignment
                                                 boundaries, areas, ownership, valuation, approvals, access and document status. Enter supported values in
    2 Technical Appraisal and Valuation
                                                 Property Information, preserve discrepancies, and verify the saved record before completing the task.
    3 Legal Title Review
                                                 Run checks for the exact stage being assessed after source data is complete. Refresh persisted results, then open
    4 Review Property BREs and Technical/Legal
                                                 Insights for that same stage and review every summary. For the credit follow-up, run Credit Assessment
                                                 checks and read Credit Assessment Insights; do not substitute an earlier-stage rerun.
    Recommendation
    5 Sanction Decision                          Prepare sanction amount, tenure, ROI,
    1 Structure Sanction Terms                   fees/insurance, CP list and documents;           No sanction action until all sanction-
    2 Sanction Approval                          complete the approval checkpoint through         blocking BREs are Pass or have approved
    3 Sanction Communication                     mhfcl_sanction_approver; issue/store sanction    deviations.
    4 E-Sign                                     communication; trigger e-sign.
    6 Pre-Disbursal Compliance
    1 Pre-Disbursal Readiness and CP Review      Verify own contribution and CERSAI release        Re-read sanction, property and document
    2 Mortgage and Original Document             conditions; confirm mortgage/originals,           evidence. Disbursal stays blocked until own
    Readiness                                    beneficiary/account, deductions and tranche       contribution is verified and CERSAI is clear,
                                                 setup.                                            or a BT charge covenant/status is recorded.
    3 Payee and Disbursal Setup
    7 Disbursal
                                                 Decide single or stage-wise release; capture
    1 Disbursal Recommendation and Tranche                                                        Disbursal evidence must match sanction and
                                                 approved amount, tranche, deductions,
    Decision                                                                                      technical readiness.
                                                 beneficiary, bank account and effective date.
    2 Execute Disbursal
    8 Post-Disbursal and PDD                     Track PDD, BT closure, mortgage follow-up
                                                                                                  No further tranche where required PDD
    1 PDD and Closure Tracking                   and unresolved queries/attachments; close or
                                                                                                  remains outstanding.
    2 Final Monitoring and Closure               keep under monitoring.
                                                 Originating RE manages presentation,             Use the SOP/CLA approval path; record the
    9 Loan Servicing                             collections, customer service and part-          request, decision and customer
                                                 payment requests on behalf of both parties.      communication.
                                                 Receive request, obtain required partner         Do not mark closed until settlement,
    10 Foreclosure and Cancellation              approval, settle the account, return originals   approval, document return and NOC
                                                 and issue NOC/closure evidence.                  evidence are recorded.

## What to do at every task boundary
-      Before opening an action, read the application, active stage, task status, assignments and latest updated time.

---
-      Complete the task form and save. Read the target record back; a successful form response is not enough until the
       stored record is confirmed.
-      When legal or technical files are supplied, extract and cross-check them before entering Property Information;
       preserve source references and conflicting values. Do not mark the property task or stage complete while its
       action is awaiting approval or its stored result cannot be reread.
-      Run the configured automated checks for the stage after material data changes. Wait for acceptance and refresh
       the persisted checks until updated_at changes.
-      Only after checks refresh, open Insights and read all relevant summaries. Capture status, failure reason, policy
       reference, next step and any linked action/form.
-      After property/technical/legal checks, rerun **Credit Assessment** checks and read its
       Insights summaries. Report every result as Pass, Fail or Incomplete.
-      For Pass, continue only when all mandatory checks and evidence are complete. For Missing or Incomplete,
       capture the stated field/document and rerun checks.
-      For Fail or Deviation, raise from the linked BRE/summary action. If none exists, use Pre-Sanction Deviations in
       Credit Assessment; use General Deviations only as its fallback.
-      Use hf_maker / maker_role for routine maker work and `mhfcl_sanction_approver` for sanction approval. Preserve
       the SOP separation in the audit narrative.

## Credit and Ops handoff
    Handoff                                Ops provides                                         Credit or approver confirms
                                           Complete borrower, KYC/KYB, property,
    Intake to Credit                       product, amount, tenure, purpose and                 Login completeness and usable evidence.
                                           source-pack index.
                                           PD, income/obligation, bureau, bank, RCU/FI          Recommendation is supported; deviations
    Credit to Technical and Legal
                                           and eligibility outputs.                             are raised correctly.
                                           Valuation, realizable value, legal title,            Collateral/security recommendation and any
    Technical and Legal to Sanction
                                           negative-property and property BRE outputs.          authority approvals.
                                           Sanction terms, CP list, execution evidence          All CP/PDD and mortgage/original-
    Sanction to Pre-Disbursal
                                           and communication.                                   document gates.
                                           Approved release/tranche setup and
    Pre-Disbursal to Disbursal                                                                  Own contribution and CERSAI gate saved;
                                                                                                 release prerequisites and approval recorded.
                                           beneficiary details.
                                           PDD status, account state, customer requests         Servicing, part-payment, foreclosure, NOC
    Post-Disbursal to Servicing/Closure
                                           and unresolved exceptions.                           and closure evidence.

## Safe stop conditions
-      The active stage, application or actor cannot be verified.
-      A mandatory task or evidence is missing, stale or contradictory.
-      Automated checks have not refreshed after a material change.
-      Insights summaries show a blocker with no approved deviation.
-      The required approval checkpoint, source document, partner decision or agreed Annexure 2B rule is unavailable.
-      The requested action is not exposed by an authorized Dash operation.

## Stage movement gate
Halo must not move an application to the next stage merely because a task was clicked, a field has a value, or an
action returned accepted. Before every stage transition, verify all five gates below and record the evidence in the
audit narrative. If any gate is not satisfied, stop and report the exact blocker.

    Gate                                   Required verification                                Pass standard
                                           Every mandatory field and UDF for the current
                                                                                                No required field is blank, placeholder,
    Data completeness                      stage is populated with a valid, internally
                                                                                                malformed or contradictory.
                                           consistent value.
                                           Every required document for the stage is             Document status is received/verified as
    Document evidence                      present, readable, correctly classified and linked   applicable; missing, unreadable or wrong
                                           to the application/entity.                           documents remain blockers.
                                           All mandatory tasks in the current stage are         Task status and saved records confirm
    Task and action completion             completed by the configured assigned role; required completion; no mandatory task remains
                                           task actions/forms have stored results.              pending, failed or unassigned.

---
                                            Automated checks have been rerun after the
                                                                                                  All mandatory checks are Pass, or each
                                            last material change; persisted checks are
    Checks and Insights                                                                           exception has an approved deviation linked to
                                            refreshed; Insights summaries were opened
                                                                                                  the source check.
                                            after refresh.
                                            Required maker/checker checkpoint, partner
                                                                                                  Approval identity, decision, date/time and
    Approval and handoff                    ratification, CP/PDD clearance or other
                                                                                                  comments are present where required.
                                            authority approval is recorded.

## Stage-specific gate checklist
    Before moving from                      Confirm data and documents                            Confirm checks, actions and approval
                                            Application identity, product/program context,        Mandatory intake tasks complete; no
    Application Creation
                                            intake facts and initial pack index.                  unresolved creation blocker.
                                            Borrower/co-applicant/co-owner, KYC/KYB,
                                                                                                  Login/completeness validation passes; required
    Borrower Primary Information            address, property snapshot, product, amount,
                                                                                                  borrower/property/loan records are saved.
                                            tenure and purpose.
                                            PD/profile, income, obligations, bureau/dedupe,       Credit BRE refreshed; summaries read;
    Credit Assessment                       bank analysis, RCU/FI where triggered and             deviations raised/approved or blockers
                                            eligibility inputs.                                   resolved.
                                            Inspection, valuation/realizable value, title/legal   Property BREs refreshed; technical/legal
    Technical and Legal Evaluation          report, approvals, access, negative-property and      recommendation complete; linked deviations
                                            required supporting documents.                        handled.
                                            Sanction amount, tenure, ROI, fees/insurance,         All sanction blockers clear; approval checkpoint
    Sanction Decision                       CP list, sanction letter/KFS and execution            recorded; communication/e-sign action
                                            evidence.                                             complete where required.
                                            CP/OTC/PDD, mortgage/original-document
                                                                                                  Readiness checks and approvals complete; no
    Pre-Disbursal Compliance                readiness, beneficiary/account and
                                                                                                  unresolved release gate.
                                            deductions/tranche setup.
                                            Approved release/tranche amount, beneficiary,         Disbursal action stored and reconciles to
    Disbursal
                                            bank details, deductions and effective date.          sanctioned terms.
                                            PDD/BT/mortgage follow-up evidence and                PDD action complete or formally escalated; no
    Post-Disbursal and PDD
                                            closure status.                                       prohibited further tranche.
                                            Collection, presentation, customer request and        Required partner approval and communication
    Loan Servicing
                                            part-payment records.                                 evidence recorded.
                                            Settlement, closure, original-document return         Closure/foreclosure approval and completion
    Foreclosure and Cancellation
                                            and NOC evidence.                                     evidence recorded.

## Hard stop rule
-      If data is filled but supporting documents are missing, the gate fails.
-      If documents are present but a check is stale, the gate fails until checks are rerun and refreshed.
-      If checks pass but a required approval or deviation decision is missing, the gate fails.
-      If Halo cannot verify a gate through an authorized Dash read, it must not infer completion.

## Application access recovery

When Halo encounters an application access or task-assignment error, first open that application's **Tasks** page (`?subject=tasks`). Click **Manage role assignments** (also shown as **Manage assignments**), assign a real eligible user to the task's configured role (`hf_maker` / `maker_role` for routine work or `mhfcl_sanction_approver` for sanction approval), save the assignment, and retry the task or action. Only report an access blocker to the user after this recovery sequence has been attempted and the returned authorization error still persists. Do not change product roles or permissions as a workaround.

## Applicant and co-applicant record capture

Whenever an applicant, co-applicant, co-borrower, or other required party is present in a task or form, Halo must create or update that person's application record as part of completing the same task/form. Do this proactively from the captured information; do not wait for the user to ask and do not leave a person to be added later. Before completing the task or moving the stage, verify that every present party is linked to the application and that the corresponding required fields and documents are recorded.

## Missing data or document query

At any application stage, when required data or a document appears to be missing, first re-verify the application's attachment list and the extracted files/content; do not rely on a single failed read or assume the evidence is absent. If it is still missing, prepare a query as a **change proposal** describing the exact missing item, affected party/task, and evidence checked. Fill the query but do not submit it on the user's behalf: ask the user to click **Save/Send**. Record the missing evidence and leave the affected task status unchanged until it is received, linked, and re-verified.

## Mandatory resale society document checklist and ZIP handling

### Separate source responsibilities

Keep the two workflows separate. Use only **matching-property** legal and technical reports to populate mapped legal,
ownership, valuation, access, plan, structural and other **Property Information / Basic Property Details** fields.
For this Gujarat B/63 case, the older Mathura `Legal.pdf` and `Technical.pdf` are wrong-property sources and must be
excluded. Reports do not replace or populate the 16-row document checklist. The other documents in the property ZIP are
inventoried and OCR-reviewed for the checklist. If the ZIP also contains a legal or technical report, route the report
to Property Information and route the remaining matching documents to the checklist. Do not copy a report value into a
checklist row merely because its filename contains a similar word.

For a **resale society** case, Halo must use the following 16 document names exactly. These are the canonical values for the `Document 1` through `Document 16` text fields; do not shorten, merge, reorder, or replace them with a filename.

`Document i` is a fixed checklist label, **not an evidence-description field**. For example, `Document 1` must be
exactly `Sale Deed – Seller to Borrower`, not `Sale deed (Gujarat property chain; Index-2 extracts...)` or any other
source-annotated variant. Cite ZIP filenames and pages separately in the source reconciliation or configured remarks.
Historical sale deeds and Index-2 extracts belong to Row 2; they do not make Row 1 available unless the deed itself
identifies the current seller-to-borrower transfer.

    Document 1   Sale Deed – Seller to Borrower
    Document 2   Prior Sale / Transfer Deeds forming Title Chain
    Document 3   Society Share Certificate – Existing Owner
    Document 4   Society Share Certificate – Transferred/Endorsed to Borrower
    Document 5   Society NOC to Mortgage/Transfer
    Document 6   Property Tax Receipts
    Document 7   Approved Plan/Layout Map
    Document 8   Possession Letter
    Document 9   Legal Search/Title Report
    Document 10  Additional Deed/Document Identified by Panel Advocate
    Document 11  MODT
    Document 12  Receipt of Registration and Stamps
    Document 13  Search and Title Report for 13/15/30 Years
    Document 14  Final Legal Opinion (FLO)
    Document 15  CERSAI Verification
    Document 16  Legal Condition document

For every index `i` from 1 through 16, the checklist workflow populates these five visible fields and keeps the same
index:

    Document i
    Original Required i
    Document Available i
    Original Available i
    Time of Submission Approved i

Do not create a second field for the same document, and do not store a document name in a different index. The index is
the join key used by the document name, availability, original status and submission timing.

### UDC storage and NDC display boundary

The current Muthoot HF NDC table intentionally displays five columns only:
`Document`, `Original Required?`, `Document Available?`, `Original Available?`, and `Time of Submission approved`.
This five-column checklist is the complete checklist workflow for this demo. Do not create or expect a sixth NDC
column for `Permitted Treatment BRE`, do not populate that field from the ZIP, and never put a BRE-treatment value into
the time-of-submission field. If the legacy `permitted_treatment_bre_i` field remains in UDC, leave it outside this
workflow and do not use it as a substitute for any checklist field.

### Source-pack and OCR procedure

When a property ZIP or folder is supplied, perform these steps in order and do not save until the source index, property
field map, and 16-row checklist matrix are complete:

1. **Read this Muthoot HF Halo Operating Guidelines file first.** Do this before opening, OCRing, classifying, extracting, saving, or reacting to any property ZIP/folder. Follow the document names, field indexes, source rules, policy mappings, timing guidance, and stop conditions in this guide.
2. Inventory every non-metadata file in the user-supplied ZIP/folder and every file already attached to the current Dash application. A chat-supplied ZIP is readable evidence before it is attached to Dash. Ignore `__MACOSX` entries and temporary lock files such as `~$...`. Do not attach it until the two field proposals are verified; then attach the original ZIP archive to this application's Property Information as required above.
3. Read every inventoried file in full. Extract text/OCR from image-only PDFs and images where supported; visually inspect low-quality scans, stamps, signatures, tables, and handwriting. A clear filename or unambiguous synonym may establish document type for this demo, even if a scan is poor; it never establishes parties, property identity, dates, execution, certification, or legal validity by itself.
4. Create a source index containing filename, page/image number, document type, parties, dates, property identifiers, extracted facts, unreadable sections, and conflicts. Route each fact only to a configured application, party, native Property Information, or Property Information UDF field. If no exact target exists, do not write it; report it as un-mapped.
5. Deduplicate exact or near-identical scans, but retain one source reference for each underlying document and record duplicate filenames in the notes. Compare party names in deeds/reports with the current application's borrower, co-borrowers, and owners; do not assume property owner and borrower are the same person.
6. Classify each file by document type and property identity separately. A clear type match is not rejected because
   parties are illegible, but a wrong-property report is excluded from property fields and does not satisfy a property-
   specific checklist row. Never relabel an unrelated file to fill a row.
7. Reconcile the ZIP/folder inventory with the application's attached-file inventory. The evidence map below is a
   classifier, not evidence by itself: filenames in this guide, old UDF values, defaults, and document names without a
   current file do not establish presence. If a supplied ZIP cannot be opened or inventoried, stop and report that
   blocker; do not mark its rows absent or present.
8. For this demo, a clearly matching file in the current supplied ZIP/folder or current Dash attachments means set both
   `Document Available i` and `Original Available i` to `Available`. This is a demo file-presence convention only; it
   does not claim physical-original custody, official execution, certification, or legal validity. A clear type match
   by filename remains `Available` when scan quality or party legibility is poor; record that uncertainty separately.
9. If a likely file exists but its document type cannot be confirmed after OCR/visual review, set both availability
   fields to `Pending` and explain why. If the complete current pack has no matching file, set `Document Available i` to
   `Not Available`; set `Original Available i` to `Not Available` when Original Required is `Yes` or `Conditional`, and
   to `N/A` when Original Required is `No` or the policy mapping says an original is not applicable. Do not use `Partial`
   for a confirmed file.
10. Set `Original Required i` and `Time of Submission Approved i` only from the explicit policy table below, regardless
    of ZIP contents. Do not infer either policy value from a filename, scan, existing row, or attachment status.

### Hard availability gate and property-details write contract

Before any checklist save, build a 16-row matrix from the current supplied ZIP/folder plus current Dash attachments and assert all of the following:

- A row may be `Available` only when a qualifying current file exists and its document type is supported by filename or
  OCR/visual evidence. The canonical table and this guideline's example filenames never create availability by themselves.
- A full-package review must reconcile every row, including rows that were previously `Available`; missing current evidence
  becomes `Not Available` (or `Pending` only when a current but unconfirmed file exists). Do not preserve stale `Available`
  statuses from an earlier upload.
- An explicitly incremental upload may update only rows supported by the newly supplied file, but it still may not mark any
  other row `Available` without a current qualifying source. If it is unclear whether the upload is complete or incremental,
  report the ambiguity and use the conservative status.
- If the supplied ZIP/folder or relevant attachment inventory cannot be read, do not use the evidence map or existing UDF
  values as a fallback and do not write availability values for the unreadable source. Report the blocker and stop before
  saving the checklist.
- `Document Available i` and `Original Available i` are demo file-presence fields. `Original Required i` and
  `Time of Submission Approved i` are policy fields and must be populated even when the document is missing.

The complete pre-write checklist matrix must contain these exact UDF keys for every index `i` from 1 through 16, each
exactly once. The second proposal may send only the values that differ from the persisted record:

    `document_i`
    `original_required_i`
    `document_available_i`
    `original_available_i`
    `time_of_submission_approved_i`

Use the explicit mapping table below for `time_of_submission_approved_i`, with only the allowed values `Sanction`, `OTC`,
`PDD`, or `Waiver`. Do not write the display label (`Time of Submission Approved i`), a value under
`permitted_treatment_bre_i`, or a blank value. The submission-treatment value is independent of whether the corresponding
document is `Available`, `Not Available`, or `Pending`.

Before reporting success, reread the saved property UDF data and compare every `time_of_submission_approved_i` value with
the mapping table and every availability value with the current attachment matrix. If any key is absent, blank, has an
unsupported value, or disagrees with the matrix, report **Checklist not persisted** and stop before checks or stage movement.

### Incremental document-update rule

Treat a later upload as incremental only when the user or attachment context explicitly identifies it as an additional
file. Re-run the evidence map for that file. If it matches a row, update that same canonical row to set both availability
fields to `Available` under the demo file-presence convention. Preserve the existing `Document i`, `Original Required i`, and
`Time of Submission Approved i` values; do not create a new row. If the upload is a complete replacement or its mode is
unclear, perform a full 16-row reconciliation instead of preserving old availability values. Reread the row after saving
and report the new source filename and update time. If the new file does not satisfy the row’s qualifier, retain or set
`Not Available` and explain why. In particular, a later generic sale deed still maps to Row 2 unless it explicitly
connects the current seller to the current borrower, in which case it may update Row 1.

### Deterministic demo checklist evidence map

Apply this map before writing the 16 rows. These files establish document-type presence for the checklist only; they may be
demo templates or unsigned drafts and must remain labelled as such in audit remarks. They do not prove official execution
and must not make a Property Information verification field positive.

    Row 1  Sale Deed – Seller to Borrower                    only a sale/conveyance deed that explicitly identifies the current seller and current borrower/transferee; no such file is established in this demo pack
    Row 2  Prior Sale / Transfer Deeds forming Title Chain   01, 02, 03, 08_index2_registration_extract_keyuri.pdf, 09_index2_registration_extract.pdf, 10_old_index2_property_search_extract.pdf
    Row 3  Society Share Certificate – Existing Owner        04_society_allotment_certificate_rajni_shamsheri_flat_B63.pdf; 21_society_allotment_certificate_rajni_shamsheri_flat_B63_scan.jpeg
    Row 4  Society Share Certificate – Transferred/Endorsed to Borrower  11_society_share_certificate_borrower_endorsed_flat_B63.pdf; 23_society_transfer_register_record_flat_B63.jpeg; 24_society_certificate_supporting_scan.jpeg
    Row 5  Society NOC to Mortgage/Transfer                  20_society_mortgage_transfer_noc_hdfc_bank_flat_B63.jpeg
    Row 6  Property Tax Receipts                              no mapped file in the supplied pack
    Row 7  Approved Plan/Layout Map                          15_property_floor_plan_layout.pdf
    Row 8  Possession Letter                                 05_possession_letter_flat_B63.pdf; 06_possession_letter_flat_B63_duplicate.pdf; 22_possession_letter_flat_B63_scan.jpeg
    Row 9  Legal Search/Title Report                         Legal_Title_Search_Report_DRAFT.pdf
    Row 10 Additional Deed/Document Identified by Advocate  no automatic match; require explicit advocate identification
    Row 11 MODT                                              MODT_title_deposit_data_sheet.docx
    Row 12 Receipt of Registration and Stamps                25_stamp_duty_valuation_record_flat_B63.jpeg and registration/stamp evidence in 01, 02, 03
    Row 13 Search and Title Report for 13/15/30 Years        search_title_report_13_15_30_years.docx
    Row 14 Final Legal Opinion (FLO)                         no final signed FLO; Legal_Title_Search_Report_DRAFT.pdf is not an FLO
    Row 15 CERSAI Verification                               CERSAI_verification_sheet.docx
    Row 16 Legal Condition document                          no mapped legal-conditions document in the supplied pack

The exclusions in the Property Information source-routing list do not suppress a mapped checklist row. For example, the
MODT and CERSAI files count as `Available` checklist artifacts in this demo while their Property Information verification
statuses remain unverified until official records are supplied.

For Row 1, a generic filename containing `sale_deed` is insufficient. The three registered sale deeds in this demo pack
contain historical or unclear parties and therefore map to Row 2 (Prior Sale / Transfer Deeds forming Title Chain), not
Row 1. Set both availability fields for Row 1 to `Not Available` unless OCR or visual review explicitly connects the deed’s seller to the
current application borrower/transferee. Do not infer that connection from a filename, address alone, or a prior-chain deed.

If the user explicitly designates a newly supplied file for a particular canonical row in the demo (for example, “use this
sale deed as Document 1”), treat that instruction as a controlled demo override for that row: update `Document Available i`
and `Original Available i` to `Available`, preserve the policy mappings, and record that the row was user-designated and
that the seller-to-borrower linkage or other qualification was not independently verified. Do not apply this override to
other rows or infer it from a generic mention of “sale deed.”

If the ZIP contains legal or technical reports, route those reports to the separate **Legal and technical document
workflow**: extract supported property, ownership, valuation, access, plan, and legal/technical details; fill the related
**Property Information / Basic Property Details** fields; save once and reread the record. Then process the remaining
ZIP documents separately for the 16-row checklist. Do not treat a checklist review as a substitute for populating
Property Information, and do not use a Legal.pdf or Technical.pdf value to fill a checklist row unless the file itself
is the matching checklist document. After both writes are verified, attach and reread the original chat ZIP in the
same Property Information record; then run **Credit Assessment** checks and read its Insights results.

### Complete demo mapping for all 16 rows

The following table is the explicit Muthoot HF demo mapping. It replaces the incomplete screenshot-only mapping. Halo
must apply one value to both mapped fields for every index; it must not leave either field blank, copy a value from a
different row, or substitute a legacy BRE-treatment value. If the policy owner later approves a different mapping,
replace this table in the guideline before processing new cases.

    Document  Checklist name                                      Original Required   Time of Submission Approved
    1         Sale Deed – Seller to Borrower                       Yes                 OTC
    2         Prior Sale / Transfer Deeds forming Title Chain      Yes                 Sanction
    3         Society Share Certificate – Existing Owner           Yes                 Sanction
    4         Society Share Certificate – Transferred/Endorsed to Borrower  Yes           PDD
    5         Society NOC to Mortgage/Transfer                      Conditional         Sanction
    6         Property Tax Receipts                                 No                  Sanction
    7         Approved Plan/Layout Map                               No                  Sanction
    8         Possession Letter                                     Conditional         Sanction
    9         Legal Search/Title Report                              No                  Sanction
    10        Additional Deed/Document Identified by Panel Advocate Conditional         Waiver
    11        MODT                                                  Yes                 PDD
    12        Receipt of Registration and Stamps                      Conditional         OTC
    13        Search and Title Report for 13/15/30 Years              Yes                 Sanction
    14        Final Legal Opinion (FLO)                               Yes                 Sanction
    15        CERSAI Verification                                    Yes                 Sanction
    16        Legal Condition document                               Conditional         PDD

`Document Available i` and `Original Available i` are driven by matching files in the current supplied ZIP/folder or
current Dash attachments, not by this policy table. For a confirmed matching file, set both fields to `Available` under
the demo file-presence convention. `Time of Submission Approved i` is the only submission-treatment field and accepts
only `Sanction`, `OTC`, `PDD`, or `Waiver`. Ignore legacy `Permitted Treatment BRE` data completely; never populate or
read it as a substitute.

### Screenshot interpretation and five-field checklist rule

The screenshot provides the `Original Required` values for Documents 1-10 and legacy treatment labels. The live UDC
does not contain a `Permitted Treatment BRE` field, so those legacy labels must not be written into any UDC field. Use
the following translation only for the valid `Time of Submission Approved` dropdown: `OTC` remains `OTC`; `PDD`
remains `PDD`; `Complete` means the document is expected by sanction and maps to `Sanction`; and `Case-specific`
maps to `Waiver` only when no fixed policy timing is approved. The explicit 16-row table above is authoritative.

For every index `i`, Halo must reconcile all five visible fields in the same 16-row matrix, then submit any changed
values in one checklist save:

    Document i
    Original Required i
    Document Available i
    Original Available i
    Time of Submission Approved i

For this demo, use this single decision rule everywhere in this guide: a clearly matching file in the current supplied
ZIP/folder or current Dash attachments sets both `Document Available i` and `Original Available i` to `Available`. This
means “file present in the demo package” only; it does not certify physical-original custody, execution, or validity. If
no matching file exists after the complete source pack is checked, set `Document Available i` to `Not Available` and
set `Original Available i` to `Not Available` for `Original Required i` = `Yes` or `Conditional`, or `N/A` for `No`/not
applicable. Use `Pending` for both only when a likely file exists but its document type cannot be confirmed. A clear
document-type filename match remains `Available` even if scan quality or party legibility is poor; record that uncertainty
separately. A wrong-property document is not a matching file for this property's row. In particular, Mathura
`Legal.pdf` is not Document 14 for the Gujarat property.

The following timing notes explain the rationale for the explicit demo mapping. They are explanatory only; the table
above is authoritative for the values written to UDC.

    Document 11  MODT                                           OTC/PDD at Pre-Disbursal
    Document 12  Receipt of Registration and Stamps             OTC or PDD after registration/stamp payment
    Document 13  Search and Title Report for 13/15/30 Years     Sanction
    Document 14  Final Legal Opinion (FLO)                      Sanction
    Document 15  CERSAI Verification                            Sanction for search; PDD for filing acknowledgement
    Document 16  Legal Condition document                       Sanction for issuing conditions; OTC/PDD for clearance

Use the following timing logic in the demo: MODT is completed after sanction when the mortgage/title deeds are deposited; registration and stamp evidence is submitted after payment or registration; the long-period title report and FLO are required before sanction; CERSAI search is checked before sanction while a post-creation filing acknowledgement may be PDD; and legal conditions are issued at sanction and tracked as OTC/PDD until cleared. Do not present these timing notes as the approved field mappings.

### No-blank indexed write rule

Before submitting a checklist proposal for review or saving, Halo must build a 16-row matrix with exactly these values
for every index: `Document i` from the
canonical list, `Original Required i` and `Time of Submission Approved i` from the table above, and evidence-backed
`Document Available i` and `Original Available i`. Blank values are not allowed. When the evidence is missing, use the
configured `Not Available` or `N/A` option as specified above; use `Pending` only for a likely file whose type remains
unconfirmed. Do not use `Partial` for a confirmed file. If a proposed `Document i` differs from the canonical string
or an availability value conflicts with the evidence rule, cancel that proposal and rebuild it before approval. After
saving, reread all five fields for all 16 indexes and
compare each value, including the **exact full canonical document name**, with the matrix. Report any mismatch, not
merely blanks. A guideline mapping error is a stop
condition only when the table above itself is missing from the version Halo actually read.

### Availability decision (authoritative)

Use the decision rule in **Screenshot interpretation and five-field checklist rule** above. It overrides any generic reference
elsewhere in this guide to proving original custody: for this demo, Original Available means matching file presence, not
physical original custody. Keep execution, certification, party linkage, and legal validity as separate evidence-backed
Property Information findings. Do not turn an absent file into `Available`; do not turn an uncertain document type into
`Not Available` when a likely file is present—use `Pending` and explain the uncertainty.

### Save and verification rule for the 16-row checklist

Prepare one complete 16-row field map before saving. Submit one checklist proposal after the property proposal,
containing each changed field/value pair once. After saving, reread every `Document i`, `Original Required i`, `Document Available i`,
`Original Available i`, and `Time of Submission Approved i` field; confirm the stored value and updated time; then
attach and verify the original chat ZIP in Property Information before running the exact active-stage checks and reading
the matching Insights summaries. A populated form, OCR result, or successful
action response alone does not prove that the document checklist was persisted or that the BRE result changed.

A Halo conversation or review result is not a database write. A checklist step marked `Completed` is provisional until a reread of the application shows the saved property/document record, the expected field values, and a newer update timestamp. If the reread shows no record or unchanged values, report **Checklist not persisted**, preserve the evidence and error, and stop before rerunning BRE checks or completing the stage. Do not claim that a checklist was filled merely because OCR, search, or a chat response completed.

### Proposed-change approval and Credit Assessment rerun

If the configured action returns **Approval required**, **Review change**, or **Waiting for your review**, the proposed
write is not yet applied. Present the complete proposal for approval. Use the configured approval control when Halo is
authorized to approve it; otherwise wait for the user to approve it. After approval, reread the application and confirm
the property/document record, every mapped checklist field, and a newer update timestamp. Attach and verify the
original chat ZIP in the same Property Information record after both field proposals are applied. Only after that
verification, run **Credit Assessment** checks when that stage is active or explicitly assessable, then read its
Insights results.

### Operator shortcut

Use this request in Halo. It invokes the ordered procedure above. Preserve existing values; add only blank, directly
supported values unless the user explicitly authorizes a correction. After saving the field proposals, upload the
chat ZIP file into this application's Property Details / Property Information Attachments before checks. Do not report completion until
the property record, every checklist row, and the ZIP attachment have been reread:

    Read this guideline first. Inventory and OCR every file in the ZIP attached to this Halo chat and current application attachments before writing. Reconcile every native Property Information field and UDF against current-source facts with filename/page references; use the old application only to check field coverage, never as a value source. Exclude wrong-property evidence and preserve conflicts. Prepare at most two complete proposals: (1) all supported non-checklist Property Information additions, then (2) all 16 canonical checklist rows and their four mapped fields. For this demo, a clearly matching current file makes both availability fields Available; a missing file is Not Available (Original Available is N/A only when Original Required is No). Apply and reread each proposal; verify all 80 checklist values including exact names. Upload the original ZIP file from this chat to this application's Property Details / Property Information Attachments and verify the file appears there. Only then request Credit Assessment and read refreshed Insights; report any upload or approval blocker. Ignore Permitted Treatment BRE fields.

---
