---
name: dash-summary-action-authoring
description: Author and verify Dash action checks, table/list summaries, and the fixed action-summary visualization helper set. Use for BRE/CAM/Insights summary actions, summary(info,...), check/4, summary charts or graphs, nil-safe summary data, rerun_application_checks_and_summaries, and list_application_summaries. Do not use dashboard chart configuration for summaries.
---

# Dash Summary Action Authoring

Read the root `AGENT.md`, use `$dash-action-authoring`, and call `describe_summary_visualizations` for chart work. Use `$dash-render-component-authoring` only when the summary/action UI explicitly accepts a shared render payload; the fixed summary helpers remain the chart API.

Read [references/summary-visualization-examples.exs](references/summary-visualization-examples.exs) for one synthetic call to every supported helper. Select the single helper that best answers the reviewer question; do not copy the gallery into a product action.

## Preserve the decision

A summary helps a reviewer understand an application. Keep exact values, status, policy thresholds, exceptions, and pass/fail outcomes visible as checks, text, lists, or tables. Add a chart only when comparison, trend, composition, distribution, change, target, range, or chronology becomes easier to understand.

Use:

```elixir
info = check(info, "Decision", :passed, required: true)
info = summary(info, "Details", :table, [["Field", "Value"], ["Status", status]])
info = summary(info, "Comparison", :visualization, bar_chart("Comparison", rows))
```

Always rebind `info`.

## Use only the fixed helper set

- Headline/goal: `metric`, `trend_metric`, `meter`, `gauge`.
- Basic/compact: `bar_chart`, `line_chart`, `area_chart`, `pie_chart`, `sparkline_chart`, `donut_chart`, `horizontal_bar_chart`.
- Multi-series: `grouped_bar_chart`, `stacked_bar_chart`, `normalized_bar_chart`.
- Distribution/cross-tab: `histogram_chart`, `boxplot_chart`, `heatmap_chart`.
- Flow/change: `funnel_chart`, `waterfall_chart`.
- Targets/ranges: `target_chart`, `bullet_chart`, `range_chart`.
- Dated events: `timeline_chart`, `milestone_chart`.

These 24 helpers are the complete summary set. Do not pass dashboard `visualization_config`, x/y field configuration, query cards, layouts, or any other dashboard chart type.

## Build safe summary data

1. Read exact fields from the current UDC/action; never invent variable names.
2. Normalize optional maps and lists before enumeration.
3. Use a header row followed by rows in the exact order documented by `describe_summary_visualizations`.
4. Keep measures/goals/ranges numeric and event dates temporal/ISO.
5. If there is no meaningful chart data, render an explicit list/table empty state.
6. Prefer one chart plus exact supporting details over a gallery of redundant charts.
7. Do not create chart wrappers, generic summary builders, or per-product visualization DSLs.

## Runtime benchmark

`put_action` does not run the summary. Use a representative non-production application:

1. Trigger or rerun the owning stage through `rerun_application_checks_and_summaries`.
2. Poll `list_application_checks` and `list_application_summaries`.
3. Confirm expected values and updated timestamps.
4. Inspect the rendered summary when UI evidence is required.
5. Query stage-action logs after reproducing a failure.

Report ingestion and runtime proof separately.
