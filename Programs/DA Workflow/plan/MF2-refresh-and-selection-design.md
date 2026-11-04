# MF2 design: tape refresh and bulk shortlist (proposal, 9 Oct 2026)

Status: DESIGN PROPOSAL. Nothing here is built yet. MF2 already has Preview/Apply shortlist, Preview/Apply final, Assign,
an include/exclude exceptions CSV, preview-created approval tasks and a "different checker" rule. This design adds the
refresh cycle and selection at scale on top.

## 1. The real process (what the design must fit)

1. Day 0: the originator shares the loan book (tape + documents). MF1 loads, screens and documents every loan. Done.
2. Weeks 1-8: the bank reviews. It raises queries (missing document, mismatch); loan-level due diligence runs. Borrowers
   keep paying, so POS, DPD, overdue and bounces move every month. Some loans prepay or close; some slip into DPD.
3. Week ~8: the originator sends a **refreshed tape at a new cut-off date**, plus documents that answer the queries.
4. The bank re-checks every loan on the **current** numbers, then shortlists and finalises the pool. It pays the
   consideration on the POS at the final cut-off.

Regulatory frame (RBI Master Direction, Transfer of Loan Exposures, 2021): the transferee does loan-level due diligence on
the whole portfolio; if it cannot, it covers at least one-third by value **and** by number at loan level, the remainder at
portfolio level, and the transferor retains 10% (MRR). The minimum holding period (3 months for tenor up to 2 years,
6 months above, counted from security registration) is re-tested at the new cut-off. The bank keeps every credit
decision; Mannjal configures the workflow (OSP role).

## 2. Market practice and where we can be better

| | Yubi Pools / nPOS (public material) | Our design |
|---|---|---|
| Pool selection | Attribute filters; analysts re-cut by geography or originator | Saved selection criteria **plus** concentration caps and a target size; system fills the pool and gives a reason for every loan left out |
| Refresh | Not described publicly | One refresh run updates every loan in place, keeps the previous values and shows what changed |
| Due diligence | MRR/one-third rule tracked | DD coverage computed live by value and count; route (100% or one-third + 10% MRR) shown at the final step |
| Exceptions | — | Three override paths: change criteria, per-loan override on the DD form, bulk CSV |
| Control | Marketplace / middleware | Bank's own instance; system proposes, maker reviews, credit head approves an exact list |

## 3. Proposed flow (one screen per decision)

**A. Refresh run** (MF1 mode "Refresh at new cut-off", same MetaFlow, same form plus the new cut-off date)
- Requires the deal terms task to be re-approved with the new cut-off date (maker-checker).
- For every loan in the deal: update in place (POS, overdue, current and max DPD, bounces, asset class, KYC), keep
  `prev_*` values and `refreshed_at`, re-run the screening and Insights, refresh the DD-review numbers.
- Each loan gets a movement label: **Still eligible / Newly rejected (reason) / Now eligible / Closed or prepaid
  (POS 0) / Not in refreshed tape / New loan (flagged, needs approval)**.
- Supplementary documents ZIP: attaches files to the matching loans; marks the related queries "document received"
  for the query owner to close (closing stays human).
- End: deal Insights and the shortlist preview show the movements; the run summary lists them.

**B. Shortlist criteria** (form on the "Shortlist and final pool" task, maker-checker)
- Target pool size (Rs) or "all qualifying"; caps: max % per state, per district, per borrower; optional tighter
  filters (min bureau score, max LTV, min seasoning); include soft-rejected loans: no (default) / only with a reason;
  ordering when over target: lowest current DPD, then highest seasoning, then lowest LTV.
- Defaults come from the deal terms, so most deals need no edits.

**C. Proposal and preview** (MF2 Preview shortlist; also run automatically at the end of a clean refresh run)
- Proposed IN: eligible, DD Pass and completed, no open query, within caps, filled to the target.
- Proposed OUT, each with one reason: hard reject (term) / soft reject (term) / DD not done or Fail / open query /
  state or district cap / over target size / closed or prepaid / not in refreshed tape.
- Preview on the task: KPIs (loans, POS, consideration at the bank share, weighted ROI, average seasoning, state mix
  against caps, DD coverage by value and count with the route it qualifies for), then tabs Proposed in / Proposed out
  by reason / Changed since refresh, each row with "Open loan".
- Download: the full proposal as CSV, attached to the deal.

**D. Overrides, cheapest first**
1. Change the criteria and preview again (covers most cases; the whole list recomputes).
2. Per-loan override on the loan's DD form ("Pool decision: include / exclude" + reason), for loans the reviewer meets
   while working. The next preview applies it.
3. Bulk CSV: edit the include/exclude column of the downloaded proposal and upload it as the exceptions file.
Hard-rejected loans can never be included; soft rejects need a reason; every override is shown in the approval view.

**E. Approval and apply** (exists in MF2): the preview creates the credit head's approval task showing the same preview
and the difference from the last approved version; Apply runs only the approved code. The final pool repeats B-E with
"Preview final", where the DD coverage gate blocks a pool that meets neither route.

## 4. Platform fit (verified mechanisms from this build)

MetaFlow form fields (date, number, options), task actions with tables, badges and `button_link`, MF-created approval
tasks (`AssignmentManager.create_task_from_config`, already used by MF2), attachments on the deal (MF2 already writes the
LMS export), `Runner.run` for Insights, per-loan UDFs for overrides. No new Dash capability is needed.

## 4A. Validation of the current DA flow (as built and tested on 8 Oct 2026)

Verdict: the intake-to-preview journey is strong and largely automated at 20 loans. It is **not yet efficient or safe
at 1,000 loans**. Items 1-4 should be fixed before a real book; 5-10 remove friction.

| # | Area | Finding | Proposed fix |
|---|---|---|---|
| 1 | Scale: run lock | MF1 locks the deal for 30 minutes with no renewal; a 1,000-loan run (about 25,000 files) will outlive it | Renew the lock in each step, or size the TTL from the row count |
| 2 | Scale: loan lookup | Insights, preview and double-sale check list the originator's applications by branch, capped at 1,000; an originator with many deals passes the cap | Read the deal's loans by ID (`lender_unique_id in [...]`, which Dash accepts) from `loan_keys`, in chunks |
| 3 | Scale: due diligence | DD is one task per loan; 1,000 manual DD tasks is weeks of clicking | Bulk DD confirmation: the reviewer confirms a filtered set (for example all eligible loans with every document present and every term met) in one approval, recorded per loan with the evidence; DD sampling for the one-third route. Needs the bank's DD policy |
| 4 | Untested | MF2 (shortlist, final, assign, LMS export), Final Cut Insights and the dashboards have never run on Dash; no 1,000-loan run yet | Test MF2 on DA-ORGY-006/008; a synthetic 1,000-loan pack built with the rule replay |
| 5 | MF2 usability | One form with six modes; the user must know the order | Task buttons per step ("Preview shortlist" on the shortlist task, "Build LMS export" on the export task), or auto-chain: refresh → preview |
| 6 | Re-typing | The Deal ID and declared totals are typed into each MetaFlow run (Dash cannot prefill a MetaFlow form from a record) | Show the Deal ID and a link to the MetaFlow on the intake task; explore a product workflow started from the Deal (unproven) |
| 7 | Checker assignment | Terms and payment tasks start with no checker; every deal needs a manual assignment | Pre-assign the checker or show who to assign in the task |
| 8 | Corrections | Re-running a tape re-creates unchanged "Not eligible" loans | Replace only when the row changed; the refresh mode (A) updates in place |
| 9 | Platform dependence | Born-in-stage creation, the direct stage update and `Runner.run` are proven but undocumented | Keep them behind one helper each, re-test after every Dash upgrade, ask the Dash team for supported APIs |
| 10 | Release hygiene | Test-only self-approval switch, MF1 log probes, placeholder phone, 8 test deals on the shared instance | Remove or confirm before any demo |

What is efficient already: one upload does screening, documents, Insights and the deal move; loans open ready in Loan
Review; the DD cockpit and the pool preview put the decision and the reason on one screen; every rule result comes from
one stored source; maker-checker and different-checker rules hold on terms and approvals.

## 5. Open questions for the bank

1. Refresh cut-off: the refresh date or the month-end before it? Does a new cut-off need terms re-approval (proposed: yes)?
2. May new loans appear in a refreshed tape? (Proposed: flagged, excluded unless approved.)
3. Concentration caps and target size values; ordering rule when the pool is over target.
4. DD route: 100% loan-level (no MRR) or one-third + 10% MRR.
5. Should soft-rejected loans ever be included, and who approves that (proposed: credit head through the approval task)?
6. Does the consideration use POS at the final refresh cut-off (proposed: yes)?

## Sources
- [Vinod Kothari: RBI norms on transfer of loan exposures](https://vinodkothari.com/2021/09/rbi-norms-on-transfer-of-loan-exposures/)
- [Mondaq: RBI's framework for transfer of loan assets](https://www.mondaq.com/india/financial-services/1116122/rbi39s-framework-for-transfer-of-loan-assets)
- [Yubi Pools compliance update](https://www.go-yubi.com/blog/credpool-product-updates-compliance/)
- [Karnataka Bank and Northern Arc nPOS (Business Standard)](https://www.business-standard.com/content/press-releases-ani/karnataka-bank-partners-with-northern-arc-capital-limited-northern-arc-npos-platform-for-colending-pool-buyout-124013100256_1.html)
