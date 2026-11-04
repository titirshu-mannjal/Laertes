application_status = ["Pending App Review", "CAM Review Pending", "Underwriting Decision Pending", "Deviation Approval Pending", "Awaiting Sanction", "E-sign Pending - Customer", "E-sign Pending - Lender", "Doc Generation In Progress", "LSA Pending", "Awaiting Disbursement", "Disbursed", "Rejected by Mannjal", "Rejected by Lender Credit CM", "Rejected by Lender Credit Head", "Rejected by Lender CAD", "Rejected by Originator", "Customer Not Interested", "Drop"]

product_id = "18934fd6-af8d-4ca6-a6df-76cbae2dac67"

program_info = fn ->
  pi = Enum.reduce(application_status, [], fn x, acc ->
    query =
      from a in Dash.Applications.Application,
        where: a.status == ^x and a.product_id ==  ^product_id and a.archived == false,
        group_by: a.status,
        select: count(a.id)
    acc ++ [[x, Repo.all(query) |> List.first(0)]]
  end)

  total = (from a in Dash.Applications.Application, where: a.product_id == ^product_id and a.archived == false, select: count(a.id))
          |> Repo.all()
          |> List.first(0)

  # Calculate running applications by subtracting closed cases
  closed_cases = [
    "Disbursed",
    "Rejected by Mannjal",
    "Rejected by Lender Credit CM",
    "Rejected by Lender Credit Head",
    "Rejected by Lender CAD",
    "Rejected by Originator",
    "Customer Not Interested",
    "Loan Disbursed by Lender",
    "Drop",
  ]

  closed_count = Enum.reduce(closed_cases, 0, fn status, acc ->
    query =
      from a in Dash.Applications.Application,
        where: a.status == ^status and a.product_id == ^product_id and a.archived == false,
        select: count(a.id)
    acc + (Repo.all(query) |> List.first(0))
  end)

  running_applications = total - closed_count

  pi ++ [
    ["Total Applications", total],
    ["Running Applications", running_applications]
  ]
end

application_filter_options = [
  inserted_at: [label: "From Date", op: :>=, type: "datetime-local"],
  inserted_at: [label: "To Date", op: :<=, type: "datetime-local"]
]

table_columns = [
  [:pname, "Product"],
  [:stage, "Current Stage"],
  [:application_count, "No. of Applications in this Stage"]
]

header_fn = fn headers ->
  # Show all headers for vertical layout
  headers
end

row_fn = fn rows ->
  # Calculate total count
  total_count = Enum.reduce(rows, 0, fn row, acc ->
    acc + Map.get(row, :application_count, 0)
  end)

  # Create vertical layout by showing each row individually
  regular_rows = Enum.map(rows, fn row -> [
    :row, %{
      pname: [:style, "text-sm", Map.get(row, :pname, "")],
      stage: [:style, "text-sm", Map.get(row, :stage, "")],
      application_count: [:style, "text-sm font-bold", Map.get(row, :application_count, 0)]
    }
  ]end)

  # Add total row at the bottom
  total_row = [
    :row, %{
      pname: [:style, "text-sm font-bold", "TOTAL"],
      stage: [:style, "text-sm", ""],
      application_count: [:style, "text-sm font-bold", total_count]
    }
  ]

  regular_rows ++ [total_row]
end

application_query = fn params ->
  params = if Map.has_key?(params, :page_size) or Map.has_key?(params, "page_size"), do: params, else: Map.put(params, "page_size", 1000)

  # Extract date filter parameters
  from_date = Map.get(params, "inserted_at_gte") || Map.get(params, :inserted_at_gte)
  to_date = Map.get(params, "inserted_at_lte") || Map.get(params, :inserted_at_lte)

  # Build base application query with date filters
  base_app_query = from app in Dash.Applications.Application,
    where: app.product_id == ^product_id and app.archived == ^false

  base_app_query = if from_date do
    from app in base_app_query, where: app.inserted_at >= ^from_date
  else
    base_app_query
  end

  base_app_query = if to_date do
    from app in base_app_query, where: app.inserted_at <= ^to_date
  else
    base_app_query
  end

  query =
    from p in Dash.Products.Product,
      join: ar in assoc(p, :application_requirements),
      inner_lateral_join: done_stages in fragment("select stages -> i - 1 ->> 'done' as done, i from generate_series(1, jsonb_array_length(?)) as i", ar.stages),
      left_join: app in subquery(base_app_query), on: app.current_stage == fragment("?", done_stages.done),
      group_by: fragment("?", done_stages.done),
      group_by: [p.id, p.name, done_stages.i],
      select: %{pid: p.id, pname: p.name, stage: fragment("?", done_stages.done), application_count: count(app.id)},
      order_by: [p.id, done_stages.i],
      where: p.id == ^product_id

  Flop.validate_and_run(query, params, for: Dash.Applications.Application, max_limit: false, default_order: %{order_by: nil, order_direction: nil})
end

layout = [
  [
    :list, ["Loan Application Status Summary", [program_info]]
  ],
  [
    :flop_table, ["Loan Application Stage-wise Breakdown",
      [application_query, %{}, application_filter_options, table_columns],
      [header_fn, row_fn]
    ]
  ]
]
