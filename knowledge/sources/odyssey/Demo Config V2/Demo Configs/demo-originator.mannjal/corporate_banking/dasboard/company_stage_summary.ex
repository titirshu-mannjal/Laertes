# Stages from company_udc (1).exs with their task names
# stages_meta stores task display names as keys
stage_to_tasks = %{
  "Application Initialization" => [],
  "Intake Review and Document Collection" => [
    "Upload Director and Company KYC",
    "Upload Financial Statements",
    "Upload Operational Documents"
  ],
  "Appraisal and Credit Review" => [
    "Director and Company Bureau Pull",
    "Upload bank Statement and System BSA",
    "GST and Compliance Inputs",
    "Operational Review",
    "Term Sheet execution"
  ],
  "CMA Preparation and Validation" => [
    "CMA Generation and Validation"
  ],
  "Credit Note Preparation" => [
    "Credit Note Drafting",
    "Record Observations"
  ],
  "Deviation Review and Justification" => [
    "Deviation Identification and Justification"
  ],
  "Credit Sanction" => [
    "Sanction Note Generation",
    "Credit Manager Review"
  ],
  "Deviation Approval" => [
    "Deviation Approval"
  ],
  "Committee Sanction" => [
    "Committee Review and Ratification"
  ],
  "Documentation and Compliance" => [
    "Upload Sanction Documents",
    "Compliance Verification",
    "Monitoring Setup",
    "Covenant and Ratio Tracking"
  ]
}

# Define stages in the correct order (as per company_udc.exs)
application_stages = [
  "Application Initialization",
  "Intake Review and Document Collection",
  "Appraisal and Credit Review",
  "CMA Preparation and Validation",
  "Credit Note Preparation",
  "Deviation Review and Justification",
  "Credit Sanction",
  "Deviation Approval",
  "Committee Sanction",
  "Documentation and Compliance"
]

# Product ID for the company product
# Current Dash C WC product used for the end-to-end task-view testing.
product_id = "519ccf17-13b4-43a3-8b29-b50cbb113e63"

alias Dash.Repo

program_info = fn ->
  # Get total applications first to verify product_id is correct
  total_query =
    from a in Dash.Applications.Application,
      where: a.product_id == ^product_id and not a.archived,
      select: count(a.id)

  total = Repo.all(total_query) |> List.first(0)

  # Get all applications with their stages_meta
  all_apps_query =
    from a in Dash.Applications.Application,
      where: a.product_id == ^product_id and not a.archived,
      select: %{id: a.id, stages_meta: a.stages_meta}

  all_apps = Repo.all(all_apps_query)

  # Function to determine current stage for an application
  # Current stage = highest stage that has at least one completed task
  determine_current_stage = fn app ->
    stages_meta = app.stages_meta || %{}

    # Check each stage in reverse order (from last to first)
    # The first stage we find with completed tasks is the current stage
    Enum.find_value(Enum.reverse(application_stages), fn stage ->
      tasks = Map.get(stage_to_tasks, stage, [])

      if Enum.empty?(tasks) do
        # Application Initialization - check if no tasks from other stages exist
        all_other_tasks =
          stage_to_tasks
          |> Map.delete("Application Initialization")
          |> Map.values()
          |> List.flatten()

        has_any_task = Enum.any?(all_other_tasks, fn task ->
          Map.has_key?(stages_meta, task)
        end)

        if not has_any_task, do: stage, else: nil
      else
        # Check if any task from this stage is completed
        has_task = Enum.any?(tasks, fn task ->
          Map.has_key?(stages_meta, task)
        end)

        if has_task, do: stage, else: nil
      end
    end) || "Application Initialization"  # Default to Application Initialization if no stage found
  end

  # Determine current stage for each application and group by stage
  apps_by_stage =
    all_apps
    |> Enum.map(fn app -> {app.id, determine_current_stage.(app)} end)
    |> Enum.group_by(fn {_id, stage} -> stage end, fn {id, _stage} -> id end)

  # Count applications by stage in the correct order
  pi = Enum.map(application_stages, fn stage ->
    app_ids = Map.get(apps_by_stage, stage, [])
    [stage, length(app_ids)]
  end)

  pi ++ [
    ["Total Applications", total]
  ]
end

# Branch Name (Legal Entity Name) Summary
branch_summary = fn ->
  # Get all unique branch names for this product with counts
  # Also get applications without branch_name
  branch_query =
    from a in Dash.Applications.Application,
      where: a.product_id == ^product_id and not a.archived,
      group_by: a.branch_name,
      select: %{branch_name: a.branch_name, count: count(a.id)},
      order_by: [desc: count(a.id)]

  branches = Repo.all(branch_query)

  # Format as list of [branch_name, count]
  # Handle nil branch_name as "N/A" or show the actual name
  result = Enum.map(branches, fn %{branch_name: name, count: count} ->
    display_name = cond do
      name == nil -> "N/A"
      name == "" -> "N/A"
      true -> name
    end
    [display_name, count]
  end)

  # Always return the result, even if empty - don't show "No applications found"
  result
end

layout = [
  [
    :list, ["Legal Entities", [branch_summary]]
  ],
  [
    :list, ["Stagewise Summary", [program_info]]
  ]
]
