# Scalar helpers
metric("Approved amount", 250_000)
trend_metric("Monthly approvals", 18, 12)
meter("FOIR utilization", 42, 60)
gauge("Completion", 8, 10)

# Two-column helpers
bar_chart("Applications by stage", [["Stage", "Count"], ["Review", 18], ["Approval", 7]])
line_chart("Monthly approvals", [["Month", "Count"], ["2026-01", 12], ["2026-02", 18]])
area_chart("Monthly disbursal", [["Month", "Amount"], ["2026-01", 120_000], ["2026-02", 175_000]])
pie_chart("Portfolio mix", [["Segment", "Count"], ["Retail", 14], ["Business", 8]])
sparkline_chart("Seven-day volume", [["Day", "Count"], ["Mon", 9], ["Tue", 13]])
donut_chart("Decision mix", [["Decision", "Count"], ["Approved", 15], ["Declined", 4]])
horizontal_bar_chart("Exceptions", [["Reason", "Count"], ["Income document missing", 6], ["Address mismatch", 3]])
boxplot_chart("Turnaround time", [["Stage", "Hours"], ["Review", 12], ["Review", 18], ["Approval", 9]])
funnel_chart("Application funnel", [["Stage", "Count"], ["Started", 100], ["Submitted", 72], ["Approved", 31]])
waterfall_chart("Cash flow", [["Item", "Amount"], ["Income", 80_000], ["Obligations", -22_000], ["Expenses", -18_000]])

# Three-column helpers
grouped_bar_chart("Applications", [["Month", "Count", "Channel"], ["Jan", 12, "Branch"], ["Jan", 8, "Digital"]])
stacked_bar_chart("Stage workload", [["Stage", "Count", "Priority"], ["Review", 10, "Normal"], ["Review", 4, "Urgent"]])
normalized_bar_chart("Channel mix", [["Month", "Count", "Channel"], ["Jan", 12, "Branch"], ["Jan", 8, "Digital"]])
heatmap_chart("Risk matrix", [["Likelihood", "Impact", "Count"], ["Low", "High", 3], ["High", "High", 7]])
target_chart("Branch performance", [["Branch", "Actual", "Target"], ["North", 82, 90], ["West", 76, 80]])
bullet_chart("Policy targets", [["Metric", "Actual", "Target"], ["Approval rate", 68, 75]])
range_chart("Expected duration", [["Stage", "Minimum", "Maximum"], ["Review", 8, 18], ["Approval", 4, 10]])

# One-column and dated-event helpers
histogram_chart("Processing time", [["Hours"], [12], [18], [9], [24]])
timeline_chart("Application history", [["At", "Event", "Lane"], [~D[2026-01-05], "Submitted", "Application"], [~D[2026-01-07], "Reviewed", "Credit"]])
milestone_chart("Decision milestones", [["At", "Milestone", "Lane"], [~D[2026-01-05], "Submitted", "Application"], [~D[2026-01-10], "Decision due", "Credit"]])
