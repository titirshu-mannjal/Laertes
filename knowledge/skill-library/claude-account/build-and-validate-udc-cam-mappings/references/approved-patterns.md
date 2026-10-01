# Approved Patterns

Store only positive implementation patterns that have passed production execution and received explicit user approval. Read this file with the correction ledger before reusing any code.

Each pattern must state:

- pattern ID and title;
- exact approved code or mapping;
- business meaning;
- source and destination;
- client, product, configuration version, entity, and workflow scope;
- required preconditions and safe blank behavior;
- production confirmation date;
- related correction and regression-test IDs.
- whether it is global system structure or client-specific behavior;
- master-mapping entry ID when applicable.

Do not convert a pattern observed in an existing file into an approved pattern without independent validation and user confirmation.

## Production-approved patterns

## PAT-2026-001 — Literal percentage suffix after evaluated mapping

- Pattern: `<%= expression %> %` or `<%= expression %>%`
- Business meaning: Render the evaluated value followed by a visible percent sign
- Source and destination: Approved Ardent CAM v1.2, including `CAM!C23` and `CAM!D23`
- Scope: Template formatting structure; the underlying expression and field remain client- and destination-specific
- Preconditions: Destination expects text containing a percent sign; the expression returns the intended numeric/text value
- Safe blank behavior: Confirm whether a blank expression should render blank or a lone `%` for the target cell; do not assume
- Production confirmation date: 2026-08-10
- Related correction: `CORR-2026-001`
- Regression requirement: Do not classify the literal suffix as malformed EEx
- Classification: Shared template structure supported by an approved client reference; not approval of any unrelated mapping path
- Master-mapping entry: Cite exact source line and master-file fingerprint rather than inventing an ID

## PAT-2026-002 — Nil-safe first record from an exact UDC association

- Pattern: `<%= record = case Map.get(entity, :exact_udc_association) |> List.wrap() do list when is_list(list) -> Enum.at(list, 0) || %{}; %{} = value -> value; _ -> %{} end; Map.get(record, :field) || "" %>`
- Business meaning: Select the first available record from a nullable collection and return a scalar cell value without crashing the export
- Source and destination: Confirmed sole-proprietorship CAM mappings built from `UDV_udc - Copy1.exs` and exported through Dash
- Scope: Collection-backed CAM fields whose exact association and scalar field are evidenced by the supplied UDC; association names and fields remain configuration-specific
- Preconditions: The exact UDC association is verified; the destination expects one scalar value; first-record selection matches the CAM row's business meaning
- Safe blank behavior: A `nil`, empty, or unexpected association produces `%{}` and the final field lookup produces `""`
- Production confirmation date: 2026-08-10
- Related correction: `CORR-2026-002`
- Regression requirement: No direct `List.first`, piped `first()`, or internally unsafe collection helper may remain in the target expression
- Classification: Confirmed shared runtime-safety structure; not blanket approval of an association name, record-selection policy, or field mapping for another client
- Master-mapping entry: Retain the approved master entry when one exists; otherwise document UDC evidence and mark the path derived until its populated output is confirmed
