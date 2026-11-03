# Known Failures

This register contains failures confirmed by repository history or strongly
evidenced by current production patterns. It does not claim that every
strongly evidenced risk occurred in production. Apply
[source-trust-policy.md](source-trust-policy.md) when deciding whether a
correction is reusable.

## Contents

- [Confirmed runtime and data-shape failures](#confirmed-runtime-and-data-shape-failures)
- [Confirmed configuration and syntax failures](#confirmed-configuration-and-syntax-failures)
- [Confirmed mapping and extraction failures](#confirmed-mapping-and-extraction-failures)
- [Strongly evidenced risks without a confirmed incident](#strongly-evidenced-risks-without-a-confirmed-incident)
- [Regression-test minimum](#regression-test-minimum)

## Confirmed runtime and data-shape failures

### KF-001 — Expected map but received a list

- Error/failure: A form, summary, or action treats an association as one map
  while the runtime supplies a list, or a layout passes an embedded map shape
  unsupported by the target component.
- Root cause: Entity cardinality differs by association and component. The
  Ardent UBL and sanction-details history explicitly added map/list branching;
  a prior embedded UDF layout could cause a Phoenix.HTML
  Protocol.UndefinedError.
- Unsafe pattern:

      Map.get(value, :field)
      # or a scalar form layout applied to a list/map association

- Approved correction if proven: At the target boundary, branch on list/map
  shape and use the component-specific layout shape. The correction in
  276da92 and e5e10a4 is approved for those target components only; no global
  association cardinality is established.
- Regression test that should catch it: Run the target action with nil, one
  map record, one-item list, and multiple-item list. Assert no render crash
  and assert the emitted rows/fields are the intended records.
- Evidence: 276da92, “Move CIF ID capture to borrower entities and fix export
  template matching”; e5e10a4, “Fix sanction details embedded UDF map”;
  current map/list branches in
  Demo Configs/demo-lender.mannjal/FOS/shikhar_base_udc.exs and
  Demo Configs/Devel.mannjal/BRE Ownbook/action/bre_scoring_config.exs.
- Evidence status: Confirmed target-specific failure; correction is not a
  global pattern.

### KF-002 — Expected map but received nil

- Error/failure: A nested analysis, financial record, or association is
  dereferenced or destructured when it is nil.
- Root cause: Partial applications legitimately omit GST analysis, banking
  debit/credit maps, sanction details, or optional dates. Direct field access
  and arithmetic assume complete data.
- Unsafe pattern:

      %{amount: average_sales} = analysis
      acc + average_sales

- Approved correction if proven: For the cited EPL BRE, retain the accumulator
  when analysis is absent and default the amount only where that rule is
  intended. For the cited Mudra BRE, guard nil dates before Date.diff. These
  are proven corrections in their named files, not universal business
  defaults.
- Regression test that should catch it: Execute with missing GST analysis,
  missing banking debit/credit maps, nil sanction details, and nil date
  fields. Assert no exception and verify the documented fallback.
- Evidence: d46a636, “Fix EPL BRE nil accumulator in GST and banking
  Enum.reduce”; fa955c, “Updated Mudra bre file to handle nil values”;
  current defensive defaults in
  config/samfin/mudra_samfin_bc_program/actions/bre.exs and
  Demo Configs/demo-lender.mannjal/FOS/bre_shikhar.exs.
- Evidence status: Confirmed runtime failures and named corrections.

### KF-003 — Incorrect Map.get usage or direct key access

- Error/failure: A BRE/action raises KeyError or crashes while reading an
  optional field.
- Root cause: Direct struct/map access assumes the key exists, or Map.get is
  called before the value is normalized to a map.
- Unsafe pattern:

      info.application.sanction_details
      value[:field]                 # when value may not be a map

- Approved correction if proven: Use Map.get with a verified map fallback and
  normalize optional nested values before reading them. f43830d replaced
  unsafe sanction-details access with guarded Map.get calls.
- Regression test that should catch it: Remove the field, set the enclosing
  object to nil, use a string-keyed map, and use an atom-keyed map. Assert the
  action returns its documented fallback rather than raising.
- Evidence: f43830d, “Fix KeyError in ndc.exs by safely accessing
  sanction_details fields”; evidence register ER-006; current defensive reads
  in Demo Configs/demo-lender.mannjal/FOS/bre_shikhar.exs.
- Evidence status: Confirmed KeyError and strongly corroborated correction.

### KF-004 — String key versus atom key mismatch

- Error/failure: A value exists in the input but the action behaves as though
  it is missing.
- Root cause: Decoded data and structs may expose equivalent logical fields
  under different key types. Reading only one form silently selects a default.
- Unsafe pattern:

      Map.get(record, :field) || default

- Approved correction if proven: Where equivalence is verified, read the
  atom and string forms with an explicit fallback. Preserve false, zero, and
  empty-string values when they are valid data; the common truthy-or pattern
  is unsafe for those values.
- Regression test that should catch it: Run the same fixture with atom keys,
  string keys, false, zero, empty string, and absent keys. Compare each result
  to the field contract.
- Evidence: Evidence register ER-006; current production reads in
  config/supply_chain/UDV_udc.exs,
  config/corporate_banking/company_udc.exs, and
  config/evfinserv/evfinserve -3w-Battery/actions/bre.exs.
- Evidence status: Strongly evidenced current failure mode; no single
  historical incident is asserted.

### KF-005 — List.first called on nil or on the wrong cardinality

- Error/failure: A form/action raises on nil, or silently chooses an
  unintended record.
- Root cause: List.first requires a list, and first-record selection assumes
  the association is present and ordered meaningfully.
- Unsafe pattern:

      List.first(possibly_nil)

- Approved correction if proven: Normalize to a list only when the target
  association contract permits it, then use List.first with an explicit
  empty fallback. Prefer a verified ID or role predicate when first is not a
  business rule.
- Regression test that should catch it: Run nil, empty list, one record, and
  two records with reversed order. Assert both no-crash behavior and the
  intended selection semantics.
- Evidence: Current uses in
  Demo Configs/Devel.mannjal/BRE Ownbook/action/bre_scoring_config.exs and
  config/capsafe/capsafe_samfin_bc_program/action/bre.exs; repeated
  nil/list guards in the same files and evidence register ER-007.
- Evidence status: Strongly evidenced; the correct selection rule remains
  program-specific.

### KF-006 — Empty-list or missing-record accumulator failure

- Error/failure: Enum.reduce produces nil, ArithmeticError, an empty summary,
  or an incorrect pass/fail result when no valid records exist.
- Root cause: A reduce callback has no else branch, a missing record returns
  nil instead of the accumulator, or empty input is treated as a populated
  record.
- Unsafe pattern:

      Enum.reduce(records, 0, fn record, acc ->
        if valid?(record), do: acc + amount(record)
      end)

- Approved correction if proven: Every reduce branch must return the same
  accumulator type. d46a636 added else branches and amount fallbacks in the
  EPL BRE. Preserve empty-input semantics in the requirement specification.
- Regression test that should catch it: Run nil, empty list, all-invalid
  records, one valid record, and mixed valid/invalid records. Assert type,
  accumulator value, and summary state.
- Evidence: d46a636; current Enum.reduce guards in
  Demo Configs/demo-lender.mannjal/FOS/bre_shikhar.exs and
  Demo Configs/Devel.mannjal/BRE Ownbook/action/bre_scoring_config.exs.
- Evidence status: Confirmed accumulator failure and named correction.

### KF-007 — Multiple-record assumption

- Error/failure: Only one applicant, business record, or financial record is
  processed even though the application contains more than one.
- Root cause: List.first, a fixed index, or a single-record layout is used
  where the target association is repeated.
- Unsafe pattern:

      applicant = List.first(applicants)
      business_info = Enum.at(records, fixed_index)

- Approved correction if proven: Use Enum.find with a verified applicant
  predicate, or enumerate all records with a documented aggregation. The
  selection rule must come from the target program; do not promote Applicant
  or Co-Applicant selection globally.
- Regression test that should catch it: Fixture with applicant and
  co-applicant swapped, three or more applicants, multiple financial rows,
  and missing target records. Assert no record is dropped unintentionally.
- Evidence: aaf5657, “Update CAM template with co-applicant details”;
  68b31eb, “updated shikhar fos- max 4 applicant check”; current fixed-row
  and applicant-type handling in
  Demo Configs/demo-lender.mannjal/Originator - 4 [SBL]/Application Created.exs
  and Demo Configs/demo-lender.mannjal/FOS/shikhar_base_udc.exs.
- Evidence status: Strongly evidenced; no universal selection rule proven.

### KF-008 — Wrong type in boolean logic

- Error/failure: BadBooleanError crashes an eligibility check when a missing
  value makes a condition nil instead of false.
- Root cause: Elixir strict or requires boolean operands, but a short-circuit
  expression such as latest_fy[:pat] && latest_fy.pat <= 0 can return nil.
- Unsafe pattern:

      (possibly_nil && comparison) or (possibly_nil && comparison)

- Approved correction if proven: Use || when truthiness semantics are intended,
  or normalize each operand to an explicit boolean before using strict
  boolean operators. bf421d3 changed the affected expression from or to ||.
- Regression test that should catch it: Run the GRP-SEP profitability check
  with missing PAT, zero PAT, positive PAT, and both years populated. Assert
  no BadBooleanError and verify the policy result.
- Evidence: bf421d3, “Fix BadBooleanError crash in GRP-SEP profitability
  check for Kerala/Retail”; path
  Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs.
- Evidence status: Confirmed production-configuration failure and correction.

## Confirmed configuration and syntax failures

### KF-009 — Malformed Elixir or invalid AST/layout pattern

- Error/failure: A configuration fails to compile/evaluate because an AST,
  layout match, filter, or field mapping no longer matches the runtime shape.
- Root cause: A field is mapped and filtered inconsistently, an AST is edited
  without recompilation, or a copied layout pattern assumes an obsolete
  shape.
- Unsafe pattern:

      layout
      |> Enum.map(fn ["field", _, type] -> ... end)
      |> Enum.filter(fn [field | _] -> ... end)

      # without verifying every layout entry shape and field lifecycle

- Approved correction if proven: Make the smallest target-specific change
  that matches the actual layout and run compilation/evaluation. Commits
  5ad0c0c, 0559564, bace8fd, and 02e40d5 document compile/syntax fixes.
- Regression test that should catch it: Parse and evaluate every changed
  configuration in the target Dash environment, including all branches that
  build quoted ASTs and layouts.
- Evidence: 5ad0c0c, “Fix compile error in Samruthi disbursal_esign_ast”;
  0559564, “Fix syntax error in disbursal_esign_ast”; bace8fd,
  “Fix syntax errors in Kamal MFI UDC”; 02e40d5, “Fix syntax error in
  UDV_udc.exs”.
- Evidence status: Confirmed historical compile/syntax failures.

### KF-010 — Malformed EEx expression

- Error/failure: CAM/action evaluation fails, or a template emits an invalid
  value, because an EEx expression has mismatched delimiters, invalid Elixir,
  or an unavailable assign/helper.
- Root cause: Raw EEx is embedded inside large JSON-like strings and is edited
  as text without parsing/evaluating the rendered result.
- Unsafe pattern:

      "<%= expression_with_unverified_quotes_or_helper %>"

- Approved correction if proven: No universal correction is proven. Use the
  exact helper and sigil style already validated for the target deployment,
  then evaluate the action and rendered payload. Treat helper availability as
  unresolved until tested.
- Regression test that should catch it: Parse the source, evaluate EEx with
  representative assigns, render the final payload, and assert valid output
  for blank, quoted, numeric, and date values.
- Evidence: Current EEx-heavy CAM sources
  config/pratam/pratam_choice_bc_program/actions/cam_extraction.exs,
  config/samfin/mudra_samfin_bc_program/actions/cam_extraction.exs, and
  Demo Configs/Devel.mannjal/BRE Ownbook/action/cam_extraction.exs; evidence
  register ER-013. No standalone historical EEx incident is asserted.
- Evidence status: Strongly evidenced risk; correction remains deployment-
  specific.

### KF-011 — Invalid JSON from interpolation

- Error/failure: File upload succeeds or the action runs, but the generated
  CAM payload cannot be parsed as JSON or contains shifted/truncated values.
- Root cause: Cell content containing quotes, backslashes, or control
  characters is interpolated directly into a raw JSON string.
- Unsafe pattern:

      "field": "<%= @cell.("sheet:A1") %>"

      # without testing escaping of the returned value

- Approved correction if proven: No repository-wide escaping correction is
  proven. Use a target-validated encoder or an existing runtime-safe template
  mechanism; never assume raw interpolation escapes JSON.
- Regression test that should catch it: Use cell values containing quotes,
  backslashes, commas, newlines, Unicode, nil, and numbers; parse the final
  payload and compare exact decoded values.
- Evidence: Current raw JSON/EEx CAM templates in
  config/pratam/pratam_choice_bc_program/actions/cam_extraction.exs and
  Demo Configs/Devel.mannjal/BRE Ownbook/action/cam_extraction.exs; evidence
  register ER-013. No historical JSON-escaping incident is asserted.
- Evidence status: Strongly evidenced hazard, not a claimed historical event.

### KF-012 — Newline or quote corruption in raw templates

- Error/failure: A multiline action/template becomes syntactically invalid or
  a quoted label/value is cut at the first embedded quote.
- Root cause: Large heredocs/raw sigils mix Elixir strings, JSON strings, and
  EEx expressions without a render-and-parse check.
- Unsafe pattern: Editing a raw template as ordinary text and validating only
  the outer Elixir file.
- Approved correction if proven: No universal correction is proven. Keep
  delimiters explicit, use the target's validated sigil style, and validate
  both source syntax and rendered output.
- Regression test that should catch it: Include multiline values, quotes, and
  trailing newline values in a fixture workbook and assert source compilation,
  rendered JSON parsing, and exact field values.
- Evidence: Current raw sigil templates and repeated CAM source edits in
  config/pratam/pratam_choice_bc_program/actions/cam_extraction.exs,
  config/samfin/mudra_samfin_bc_program/actions/cam_extraction.exs, and
  Demo Configs/Devel.mannjal/BRE Ownbook/action/cam_extraction.exs.
- Evidence status: Strongly evidenced risk; no historical incident asserted.

## Confirmed mapping and extraction failures

### KF-013 — Wrong UDF label or embedded UDF path

- Error/failure: A value appears missing, renders under the wrong field, or a
  summary reads a different label than the form writes.
- Root cause: UDF labels are exact storage keys; labels were renamed, moved
  between entity/UDF sections, or read with a different suffix/spelling.
- Unsafe pattern:

      Map.get(udfd, "Sanction Reference Number *")
      # when the configured key is "Sanction Reference No*"

- Approved correction if proven: Align the exact UDF name across UDC,
  layout, validation, BRE/CAM reads, and exports. The sanction-details fixes
  in e5e10a4 and 9c8740a demonstrate this correction for that program.
- Regression test that should catch it: Populate every required UDF label,
  evaluate the form, read it through the BRE/CAM path, and assert exact
  round-trip equality of label and value.
- Evidence: e5e10a4, “Fix sanction details embedded UDF map”; 9c8740a,
  “Adjust sanction capture/checklist UDF layouts”; current sanction UDF
  definitions and reads in Demo Configs/demo-lender.mannjal/A UBL/udc.exs.
- Evidence status: Confirmed target-specific label/path failure.

### KF-014 — Wrong entity or association path

- Error/failure: A field is captured in one entity but a later task/export
  reads another entity, so the value appears absent or is exported from the
  wrong record.
- Root cause: Entity ownership was inferred from a nearby section or legacy
  path instead of the current program schema.
- Unsafe pattern: Store a borrower identifier under sanction_details when the
  export consumes borrower entity udfd.
- Approved correction if proven: Move the field to the entity consumed by the
  target task and update all related UDC, form, action, RBAC, and export paths.
  276da92 proves this correction for CIF ID in Ardent UBL only.
- Regression test that should catch it: Create one application with distinct
  values on each candidate entity, run the capture action and export, and
  assert the output comes from the intended entity only.
- Evidence: 276da92, “Move CIF ID capture to borrower entities and fix export
  template matching”; path Demo Configs/demo-originator.mannjal/ardent_ubl/UBL_udc.exs.
- Evidence status: Confirmed target-specific entity-routing failure.

### KF-015 — Wrong applicant index or fixed-row assumption

- Error/failure: CAM or BRE values belong to the wrong applicant/co-applicant,
  or a later applicant is ignored.
- Root cause: Spreadsheet row/cell positions or list indexes are used as
  identity. Applicant order is not a universal identity contract.
- Unsafe pattern:

      Enum.at(applicants, 1)
      @cell.("cam:B14")   # treated as a permanent applicant identity

- Approved correction if proven: Use a target-template row manifest plus an
  evidenced identity field or applicant_type rule. No global applicant index
  is approved.
- Regression test that should catch it: Swap applicant rows, add/remove a
  co-applicant, and test the maximum supported count. Compare every emitted
  entity name, type, and field to the source fixture.
- Evidence: aaf5657, “Update CAM template with co-applicant details”;
  68b31eb, “updated shikhar fos- max 4 applicant check”; current fixed-row
  mappings in Demo Configs/demo-lender.mannjal/Originator - 4 [SBL]/Application Created.exs.
- Evidence status: Strongly evidenced mapping failure mode; target rule
  remains specific.

### KF-016 — CAM extraction returns incorrect values despite successful upload

- Error/failure: The workbook is accepted and the action completes, but a
  field contains a neighboring cell's value.
- Root cause: The template coordinate, sheet name, or field mapping is wrong;
  successful file upload does not validate semantic mapping.
- Unsafe pattern:

      "mobile_number": "<%= @cell.("cam:M12") %>"

      # when the verified source cell is cam:L12

- Approved correction if proven: Update the mapping to the verified template
  coordinate and compare extraction against a fixture workbook. Commit
  027dd30 changed the Mudra mobile mapping from cam:M12 to cam:L12.
- Regression test that should catch it: Put distinct sentinel values in every
  neighboring candidate cell, run extraction, and assert the output field
  equals only the manifest coordinate. Include blank and shifted-row cases.
- Evidence: 027dd30 and ce45769, both titled “Fixed cam_extraction file for
  mudra”; production paths
  config/mudra/mudra_sfpl_bc_program/actions/cam_extraction.exs and
  config/samfin/mudra_samfin_bc_program/actions/cam_extraction.exs.
- Evidence status: Confirmed semantic extraction failure despite a working
  extraction action.

### KF-017 — Template filename mismatch

- Error/failure: The expected CAM/export template is present under a
  deployment filename but the action cannot select it.
- Root cause: Exact filename assumptions conflict with renamed or numbered
  desktop-pack files.
- Unsafe pattern: Select only client_name == "data.xlsx" or only an
  unnumbered filename when the deployed artifact is cam.xlsx or
  2.Contact_Reference.xlsx.
- Approved correction if proven: Use the exact target deployment names and
  any numbered-name handling proven by the target. Commit 9cf1bec changed
  CAM requirements from data.xlsx to cam.xlsx; 276da92 added target-specific
  numbered filename matching.
- Regression test that should catch it: Run selection against exact,
  numbered, missing, duplicate, and similarly named files. Assert the
  selected artifact and reject ambiguous matches.
- Evidence: 9cf1bec, “changed required file name for cam extraction to
  cam.xlsx from data.xlsx in all programs”; 276da92 export-template matching
  changes.
- Evidence status: Confirmed filename/configuration failure; matching policy
  remains deployment-specific.

## Strongly evidenced risks without a confirmed incident

These entries are included as test-worthy hazards, not as claims that the
repository history contains the exact incident.

### KF-018 — Undefined helper function

- Error/failure: Source evaluates or renders with an undefined helper, missing
  module, or unavailable EEx assign.
- Root cause: Production files reference Dash helpers such as cell readers,
  attachment helpers, layout utilities, or renderer functions whose
  availability is deployment/runtime-specific.
- Unsafe pattern: Copy a helper call because it appears in another program.
- Approved correction if proven: No global correction. Verify the helper
  definition or Dash runtime availability in the target environment before
  use; otherwise replace it with a target-proven pattern.
- Regression test that should catch it: Evaluate the source in the target Dash
  environment and execute the action with a minimal valid application.
- Evidence: Evidence register ER-009 and ER-013; current references in
  config/corporate_banking/company_udc.exs,
  config/supply_chain/UDV_udc.exs, and
  Demo Configs/Devel.mannjal/BRE Ownbook/action/cam_extraction.exs.
- Evidence status: Strongly evidenced runtime risk; no standalone incident
  asserted.

### KF-019 — Wrong type formatting for dates, money, or booleans

- Error/failure: A value is displayed or scored incorrectly, or a formatter
  crashes because it assumes Date, Money, integer, string, or boolean.
- Root cause: Current files use field-specific conversions, while the
  repository does not establish one universal amount unit or date encoding.
- Unsafe pattern: Divide every amount by 100, call Date.diff on strings/nil,
  or stringify booleans without the target contract.
- Approved correction if proven: Use the field's verified type/unit contract
  and explicit guards. Nil date guards are proven by fa955c; boolean
  normalization is proven by bf421d3. No universal money/date formatter is
  approved.
- Regression test that should catch it: Test nil, Date, ISO string, Money-like
  map, integer, decimal, true, false, and malformed values with expected
  target-specific output.
- Evidence: fa955c, bf421d3; evidence register ER-014 and ER-021; current
  formatters in config/evfinserv/evfinserve -3w-Battery/actions/bre.exs.
- Evidence status: Strongly evidenced and partly confirmed; unit semantics
  remain program-specific.

### KF-020 — Core schema path mismatch in a mapping reference

- Error/failure: A mapping reads a path that is not present in the controlled
  core schema, such as `loan_requirements` when the schema exposes
  `loan_requirement`.
- Root cause: A pluralized or copied path is treated as equivalent without
  checking the authoritative schema.
- Unsafe pattern: Implementing or validating a mapping solely because a
  similarly named association appears in another file.
- Approved correction if proven: Use the exact schema path, or record an
  explicitly evidenced UDF/derived path. No synonym or pluralization rule is
  approved.
- Regression test that should catch it: Run schema/path cross-file validation
  and assert that every source path resolves to the intended entity and
  cardinality.
- Evidence: Odyssey
  `references/mapping fields.ex:14-18` and Odyssey
  `config/master_schema.json`.
- Evidence status: Strongly evidenced Odyssey reference failure; not a global
  Dash path rule.

### KF-021 — Exact UDF label mismatch between UDC and CAM

- Error/failure: CAM extraction writes a UDF key that the UDC does not define,
  so upload may succeed while the intended value is not stored under the
  configured field.
- Root cause: Case, punctuation, or mandatory-marker suffix changes are
  treated as cosmetic.
- Unsafe pattern: `Occupation*` in CAM when the target UDC defines
  `Occupation**`.
- Approved correction if proven: Cross-check exact UDF keys against the target
  UDC and runtime record shape before extraction testing.
- Regression test that should catch it: Seed distinct sentinel values for
  every CAM UDF mapping and compare the stored `udfd` keys and values exactly.
- Evidence: Odyssey
  `config/samfin/mudra_samfin_bc_program/udc.exs:23` versus
  `config/samfin/mudra_samfin_bc_program/actions/cam_extraction.exs:1115`.
- Evidence status: Strongly evidenced static mismatch; runtime storage result
  remains to be tested.

### KF-022 — Malformed mapping-reference expression

- Error/failure: A copied mapping expression cannot parse or render because
  it contains an incomplete pipeline, stray delimiter, or malformed EEx.
- Root cause: A reference library is treated as executable production code
  without parsing each expression and its rendered output.
- Unsafe pattern: Copying an expression from a mixed-purpose mapping file
  without syntax validation.
- Approved correction if proven: Parse and evaluate the exact expression in
  the target action/template context; reject malformed expressions.
- Regression test that should catch it: Run Elixir/EEx parsing and rendered
  JSON validation for every selected mapping entry.
- Evidence: Odyssey
  `references/mapping fields.ex:144` and `:522`.
- Evidence status: Confirmed malformed entries in a reference file; not proof
  that every surrounding mapping is invalid.

### KF-023 — Empty or invalid UDV required-field definition

- Error/failure: A UDV appears attached but validates no meaningful UDF field,
  reducing the expected validation coverage.
- Root cause: `udf_required_fields = []` or `udf_required_fields = [""]` is
  retained during copying or refactoring.
- Unsafe pattern: Treating the presence of a UDV callback as proof that it
  validates the intended field set.
- Approved correction if proven: Require a target-backed, non-empty field list
  and test the callback with missing and populated values.
- Regression test that should catch it: Static validation must reject empty
  required-field lists; runtime tests must demonstrate both failure and pass
  behavior for each required field.
- Evidence: Odyssey
  `config/supply_chain/UDV_udc.exs:888` and around `:2595`.
- Evidence status: Strongly evidenced Odyssey risk; UDV lifecycle and error
  presentation remain target-runtime questions.

### KF-024 — Structurally valid XLSX fails or mis-maps at export time

- Error/failure: An XLSX passes ZIP/XML checks, reopens in an office suite,
  has balanced-looking EEx, uploads successfully, and still returns `Export
  failed, try again` or produces incorrect values in Dash.
- Root cause: Structural checks validate the container, not the Dash renderer.
  Expressions, assigns, helpers, association shapes, or per-cell output types
  were changed without executing the actual export contract.
- Unsafe pattern: Declaring an export fixed after OOXML repair, static UDF
  comparison, LibreOffice reopen, or template upload alone.
- Approved correction if proven: Preserve the target-proven workbook and
  renderer expression style. Run the real export against a fresh application,
  download the result, reopen it, and compare mapped sentinel values section
  by section. Test nil/not-loaded and repeated-record cases.
- Regression test that should catch it: A representative application must
  render and download the workbook; assertions must cover every dynamic
  section, exact filenames/permissions, calculated values, empty optionals,
  and the documented repeated-record limit.
- Evidence: User-confirmed failure of the structurally repaired Gold Loan
  predecessor and user-confirmed working replacement reviewed on 2026-09-23;
  `references/lessons-from-gold-loan.md` records the artifact comparison.
- Evidence status: Confirmed target-runtime failure. The replacement's exact
  formulas remain Gold Loan-specific.

### KF-025 — MetaFlow crashes the Dash node when parallel steps copy helper closures

- Error/failure: A bulk MetaFlow stalls after its first steps with no logs; the
  instance returns HTTP 502 and restarts; the poller re-picks the run.
- Root cause: Helpers bound once in the DAG configuration function are
  eval-created closures carrying every earlier helper in their environment.
  Parallel steps are copied into separate processes without shared structure,
  so the copied term grows exponentially (23 helpers crashed; 11-12 did not).
- Unsafe pattern: Many `name = fn ... end` helpers at the top of the config
  function, used by generated row steps; `spawn_monitor(fn -> ... end)` inside
  a step.
- Approved correction if proven: Keep helpers in `helpers_ast = quote do ...
  end` and `unquote(helpers_ast)` at the top of each step body (EPL
  `unquote(workbook_xml_helpers_ast)` pattern); spawn no closures in steps.
- Regression test that should catch it: A 3-row run that completes every row
  step, then the full pack; watch `get_recent_logs` for a restart.
- Evidence: DA program, dash.mannjal.com, 2026-10-08 (runs 5094dd8e crash;
  d6edea13 fixed); `references/lessons-from-da-program.md` §3.1.
- Evidence status: Confirmed target-runtime failure.

### KF-026 — Directly moved applications show no Insights and still open on stage 1

- Error/failure: Records moved by a direct `completed_stage` update open on
  the old stage, with empty Insights.
- Root cause: The update does not run the target stage's action, and the page
  opens on the stage that has check/summary records.
- Unsafe pattern: Rely on a stage action or the move itself to generate
  Insights for MetaFlow-created records.
- Approved correction if proven: Create records directly in the working stage
  (`completed_stage` + `stages_meta` in the template), then call
  `Dash.Automation.Runner.run(id, stage)`.
- Regression test that should catch it: After an intake run, every child has a
  check record for the working stage; open one in the UI during the run.
- Evidence: DA program 2026-10-08 (DA-ORGY-004/005 failed, DA-ORGY-006
  passed); lessons-from-da-program.md §3.2-3.3.
- Evidence status: Confirmed target-runtime failure.

### KF-027 — Two action scripts on one stage duplicate every Insights section

- Error/failure: Each section appears twice on the stage's Insights.
- Root cause: Dash chains a stage's scripts and joins their outputs.
- Approved correction if proven: One script per stage; fold extra views into
  it as a function.
- Evidence: DA program 2026-10-08, DA Deal Pool Review; lessons §3.5.
- Evidence status: Confirmed target-runtime failure.

### KF-028 — UI change does not appear on existing records

- Error/failure: A new task-action layout or button is missing on records
  created before the UDC upload.
- Root cause: Each task stores its action code when it is created.
- Approved correction if proven: Test on a newly created record; tell users
  that existing records keep the earlier version.
- Evidence: DA program 2026-10-08 (DD review, pool preview); lessons §3.6.
- Evidence status: Confirmed target-runtime behaviour.

### KF-029 — MCP `update_application` wipes udfd

- Error/failure: Fields set earlier disappear after an MCP update (status
  change, lock clear).
- Root cause: `udf_data` replaces the whole udfd; an update without it once
  cleared udfd.
- Approved correction if proven: Send the complete field set on every MCP
  update and read it back.
- Evidence: DA program 2026-10-08 (DA-ORGY-003 terms wiped twice); lessons §3.7.
- Evidence status: Confirmed target-runtime behaviour.

### KF-030 — Scoped task-action form wipes every other udfd field

- Error/failure: Saving a task-action form that edits a subset of application udfd fields leaves only those fields on the
  record; terms, limits, computed fields and record lists disappear, and downstream steps refuse ("bank share must be
  above 0") or lose data.
- Root cause: `DashWeb.ProductApplicationLive.FormComponent` with `layout_key` and `[["udfd", "udf", "udf"]]` casts
  udfd from the form's fields only and saves it over the whole map.
- Unsafe pattern: Several scoped forms over the same application udfd without a `udv`.
- Approved correction if proven: The `udv` must merge at write time:
  `udv: fn cs -> Ecto.Changeset.prepare_changes(cs, fn cs -> saved = cs.repo.get(Dash.Applications.Application, cs.data.id).udfd || %{}; Ecto.Changeset.put_change(cs, :udfd, Map.merge(saved, Ecto.Changeset.get_field(cs, :udfd) || %{})) end) end`.
  A direct `put_change` merge inside `udv` does NOT work: Dash applies `udv` before it casts the form params, and the cast
  replaces udfd again (2026-10-09: DA-ORGY-012 deal 25 → 3 fields, two loans 69 → 4, after the direct merge was deployed).
  Server test on a DA test record: plain cast kept 1 of 4 fields; `prepare_changes` kept 4 of 4 with `udv` applied before or
  after the cast. Existing tasks keep the old code until their stored action is refreshed.
- Regression test that should catch it: Count udfd keys before and after saving each scoped form on a test record; also run
  the stored `udv` on a changeset whose data udfd is `%{}` and check that every field survives.
- Evidence: DA program 2026-10-09 (DA-ORGY-011 25 → 7 fields; LN00104 61 → 4); lessons-from-da-program.md §3.11.
- Evidence status: Confirmed target-runtime failure.

## Regression-test minimum

Every new program should include fixtures for:

- nil, empty map, empty list, singleton map/list, and multiple records;
- atom-keyed and string-keyed maps;
- missing, blank, quoted, multiline, malformed, and wrongly typed values;
- exact UDF labels and entity paths;
- applicant order changes and multiple applicants;
- every CAM sheet/cell mapping with distinct neighboring sentinel values;
- exact, numbered, missing, and duplicate template filenames;
- source compilation, EEx evaluation, rendered JSON parsing, action execution,
  and Dash integration behavior;
- actual template render, download, reopen, and semantic value comparison.

A failure correction is not reusable merely because it prevents a crash. Verify
that it preserves the program's intended business result and record the
evidence before promoting it to a shared pattern.
