# Client Configuration Registry

Use one entry per client/configuration version. Keep different clients isolated even when their files look similar.

## Entry template

```markdown
## Client: <exact client name> — Version: <version>

- Status: Draft | Provisionally validated | System accepted | Production validated
- Originator:
- Lender:
- Product/program:
- Applicable entities/constitutions:
- Roles and workflow:
- UDC source file and trust level:
- CAM source file and trust level:
- Master mapping scheme version:
- Approved shared system patterns:
- Client-only mappings and rules:
- Required forms/tasks/UDFs/calculations:
- Known exclusions and differences from reference clients:
- Production test evidence:
- User confirmation date:
```

## Isolation rules

- Never merge client registries.
- Never reuse a client-only entry without explicit approval for the target client.
- Record the origin of every reused mapping.
- Compare reference and target clients field by field; do not perform blind client-name substitution.
- If the target client requirement is absent, record it as unresolved rather than inheriting the reference client's behavior.

## Registered clients

## Client: Ardent — Reference set received 2026-08-10

- Status: Production validated by explicit user designation of the UDC/CAM pair as perfect and working
- Internal reference label: The UDC header identifies `ACPL UBL`; preserve this distinction and do not assume it is interchangeable with the client name in another context
- Originator: Not separately confirmed
- Lender/partner: The UDC states that credit decisions, deviations, and funds stay with Ardent plus partner; do not infer a more specific legal relationship
- Product/program: The CAM displays `Unsecured Business loan` and `GRP Program`; the UDC contains multiple eligibility program paths
- Applicable entities/constitutions: Use only the exact routing encoded in the approved UDC
- Roles and workflow: `maker:role:ubl_maker` and `checker:role:ubl_checker`; use exact UDC task/form definitions
- UDC source identity: `UBL_udc(1).exs`, SHA-256 `b32d35effd093b0001a612de560879a83cf6f913bc8bab79f1bf0af68ae1b75b`
- CAM source identity: `cam11.xlsx`, Version 1.2 dated 01-Dec-2025, SHA-256 `13afc22aa6d73f06c9171d7e20679217efcf6944b0399cbcbaed23ed5fdc246e`
- Master mapping source identity: `mapping fields.ex`, SHA-256 `a91dd58c4f37021937750144f39b802b32459373a8a22814d13ca24beadc051e`
- Approved shared system patterns: Only entries separately recorded in `approved-patterns.md`
- Client-only mappings and rules: All UDC/CAM behavior is Ardent-only by default
- Known exclusions and differences from reference clients: No other client comparison has been approved yet
- Production test evidence: User explicitly identified this pair as the perfect Ardent reference
- User confirmation date: 2026-08-10
- Reference location: Attached to the claude.ai project **Mannjal UDC-CAM Mappings** as `UBL_udc.exs`, `cam11.xlsx`, and `mapping fields.ex`
- Identity re-verified: 2026-08-11 — UDC and CAM hashes matched byte-for-byte from the project; master catalog byte hash **Not tested** through text transport, structural signature matched
- Structural baseline: Recorded in `ardent-reference-structure.md`; authored mappings confined to `CAM`, `Input ` (trailing space significant), `Banking`, `Liability Sheet`
- Open items: `Banking!L21/L22/L39/L40/L57/L58/L75/L76/L93/L111` hold static account numbers and account types rather than mappings — **Invalid, pending user confirmation**, not ledgered. Five CAM `get("…")` labels unresolved against the UDC text — **Requires clarification**
- Scope caution: The user's "perfect" designation covers the pair as a working production artifact. It does not certify the static Banking cells above, and it does not extend to any other client
