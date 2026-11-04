# Halo model capability and feedback matrix

## Test scope

This note compares Halo behavior observed with Sarvam 105B and GLM 5.3 Flash. It is a model capability evaluation,
not a general Halo guideline or a confirmed platform defect. The same prompts, files and task context should be reused
for a fair comparison.

## Use-case comparison matrix

| Halo use case | Sarvam 105B behavior observed | GLM 5.3 Flash behavior observed | Assessment | Feedback / next test |
|---|---|---|---|---|
| **Evidence-to-Record Copilot** | Initially asked the user for borrower details instead of proactively reading the uploaded ZIP. After prompting, it read the ZIP and extracted applicant, co-applicant, property and application values. | Proactively read the case pack, created borrower/co-applicant records, attached KYC evidence, created four KYC records, and reconciled four bank accounts with statement evidence. | 105B can use uploaded evidence after prompting; GLM was more proactive and completed a deeper record-capture path in this run. | Test automatic case-pack inspection and require a distinct create-versus-update check before every record write. |
| **Application Attention and Recovery** | Correctly identified that an L1 Approver could not start a maker-assigned task. After `retry`, it successfully prepared/applied the start-task change and read the active action. | Completed the first two stage tasks, recovered from a broken Property Details action, detected an auto-started Loan Requirement task after rereading, and stopped short of claiming completion when stage movement remained gated. | GLM demonstrated stronger same-chat state tracking and bounded recovery; both preserved important authorization state. | Preserve blocker explanations, cap retries, and require explicit authorization for any fallback path or stage-forward operation outside the configured task action. |
| **Missing-Evidence Query Copilot** | Reported one unreadable ZIP item but did not identify the filename or reason. | Also reported one unreadable item without identifying it or its reason. | Gap in both runs. | Return the exact unreadable filename, failure reason and whether remaining files were inspected. |
| **Credit-Pack Reconciliation** | Extracted values after prompting, but no cross-document contradiction check was demonstrated. | Cross-checked OCR ambiguity against the CAM report and sanction letter; surfaced ₹18,00,000 versus ₹20,00,000 and stated which value it used. | GLM showed stronger reconciliation in this sample. | Run the same contradictory-value case on 105B and require source-by-source conflict reporting. |
| **Traceable Document Intelligence** | Listed extracted values but did not provide page-level citations, confidence or validation status. | Named source documents and explained the conflicting loan amount, but page-level citations, confidence and validation status were not shown. | Partial in both runs. | Require document, page, confidence and validation metadata for every populated value. |
| **Approval-Safe Workflow Execution** | Mixed proposal/apply/read steps, then reported completion; after prompting, prepared proposals for both applicant records and asked for approval before submission. | Clearly proposed, applied and reread the application, then reported it as created and verified. | GLM was clearer on state transitions; 105B improved after prompting. | Test that both models distinguish Proposed, Applied and Verified and never infer completion without a reread. |
| **Internal Audit Copilot** | Reported an application ID, status, stage and active tasks, but did not clearly separate persisted facts from unsupported file-availability claims. | Reported application/source evidence, surfaced amount and account discrepancies, explained an accidental overwrite, restored the record, and stopped further writes when duplication was suspected. | GLM produced the more auditable summary and recovery trail in this sample. | Require every summary claim and every create/update count to be tied to a current reread. |

## DeepSeek V4 Flash comparison run — new chat

Case: `SH 1044 SACHIN YADAV.zip` (one item marked unreadable).

- Proactively discovered the program context, guidance, available operations and application form schema before writing.
- Read multiple case documents and synthesized borrower, co-applicant, property, fee, loan-purpose, tenure and sanction
  facts.
- Prepared and applied the application proposal, then reread the application before reporting it as created.
- Reported the application ID, current stage, status, branch, requested amount and source-document facts in a structured
  summary.
- The transcript did not identify the unreadable item, show page-level citations/confidence, or continue into task/form
  capture, so those remain open comparison points.

## Model-specific transcript evidence

### Sarvam 105B — `SH 1063 MILIND JAGTAP.zip`

- Attempted unavailable operations named `get_application` and `describe_application_form`.
- Initially claimed the uploaded files were available/attachable without confirming readability or application linkage.
- After the user asked whether the ZIP could be read, extracted borrower and co-applicant information and prepared (but
  did not submit) proposals for both records.
- Repeated `Connection lost. Reconnecting…` messages were observed during the conversation.

### GLM 5.3 Flash — `SH 1007 VINOD KHUMAN.zip`

- Proactively discovered the program role, create operation, form schema and guidance before writing.
- Cross-checked ambiguous OCR data against the CAM report and sanction letter, surfacing the ₹18,00,000 versus
  ₹20,00,000 discrepancy.
- Followed a clear propose → apply → reread sequence and reported the application as created and verified after reread.
- Accepted the instruction to continue through configured tasks and action/forms only.

### GLM 5.3 Flash same-chat continuation — remaining stage tasks

- Completed `Capture Borrower Information`, including borrower/co-applicant records and four KYC records, then started
  `Capture Basic Property Details and Complete Login Check`.
- The Property Details task action failed to prepare twice. GLM inspected the task state, read the available form
  schema and used the property form's New Record path to create a documented property record, then completed the task.
- The final Loan Requirement task initially had no start/complete action and a permission denial. After rereading the
  tasks page, GLM detected that the task had auto-started, opened the form, populated nine fields from CAM/sanction/
  application evidence, and saved it through the task action.
- Task completion remained server-gated after the record save. GLM reread the task and application state and proposed a
  stage-forward operation as the legitimate next step rather than claiming completion.
- This demonstrates strong same-chat state tracking and bounded recovery, while the direct New Record fallback and
  stage-forward proposal should be explicitly checked against the requirement to use task/action forms only.

### GLM 5.3 Flash continuation — Banking Statement Analysis

- Extracted and reconciled four distinct bank accounts across the borrower and co-applicant, including ABB figures,
  EMI debits, NACH/PDC details and bounce evidence.
- Before writing, responded to a duplicate-record concern by rereading the task action and application state.
- Detected that the task action remained bound to the selected Canara record; an SBI submission had overwritten that
  record instead of creating a new one. Restored the Canara values and cleared the residual account-age value.
- When the user again reported a duplicate, stopped all writes and produced an exact current-state accounting rather
  than continuing mutations.
- Strong recovery and stop behavior were demonstrated, but the initial overwrite shows that record-selection state must
  be checked before every create/update and that direct New Record fallbacks need explicit approval.

### GLM 5.3 Flash continuation — task/action execution

- Read all three pending stage tasks, started `Capture Borrower Information`, and read the configured action forms.
- Created the primary borrower record with 16 proposed fields, then inspected the KYC action and application files.
- Attached the KYC PDF, reread the file list, inspected the KYC contents, and recorded borrower PAN KYC after resolving the
  required `document_uid` input through successive validation feedback.
- When the selected-record form could not create the co-borrower and repeated retries failed, stopped retrying and used
  the form's New Record path; created the co-applicant record with 19 proposed fields.
- Updated the borrower's remaining profile fields and created the remaining borrower/co-applicant Aadhaar and PAN KYC
  records through the available forms.
- Strong workflow persistence and recovery were demonstrated. The `document_uid` interpretation as the actual PAN
  number was confirmed correct. The direct New Record fallback remains an audit-policy review point.

## Platform and model-service feedback

| Area | Observation | Status | Feedback for Sarvam / platform team |
|---|---|---|---|
| **API constraints** | Earlier max-completion-size limit was restrictive. | Solved. | Thank Sarvam for removing the constraint. |
| **Context limits** | Sarvam 105B rejected a conversation with fewer than 10 messages as “too long”; exact limit/cause unclear. | Unresolved. | Publish clear model-specific context limits and remove or raise the restrictive admission threshold. |
| **Model selection** | GLM 5.3 Flash and DeepSeek V4 Flash handled recent chats, while 105B failed context admission in one case. | Under evaluation. | Provide preflight context checks and a fallback path that preserves application evidence. |
| **API instability** | Repeated `Connection lost. Reconnecting…` messages occurred with 105B. | Observed; frequency and trigger unquantified. | Investigate session/network stability, retry behavior and preservation of conversation/file context. |
| **Output consistency** | 105B changed from “I need the borrower details” to successful ZIP extraction after an explicit user prompt. | Under evaluation. | Test proactive versus prompted evidence use across repeated runs. |
| **Document/page limits** | One unreadable ZIP item was reported by both runs, without file-level diagnosis. | Unresolved. | Return per-file readability, page coverage and extraction status. |
| **Latency and retries** | Reconnect events were observed with 105B; no timing baseline was captured. | Under evaluation. | Capture latency, retry count, timeout behavior and whether state is preserved. |
| **Model quality** | 105B needed prompting for evidence use; GLM showed stronger proactive reconciliation in the supplied samples. | Preliminary only. | Repeat with matched cases and score each Halo use case using the matrix above. |
| **Current blockers** | 105B tool-name grounding, proactive ZIP inspection and unidentified unreadable files. | Open. | Confirm whether these are model behavior, orchestration, tool-registry or attachment-service issues. |
