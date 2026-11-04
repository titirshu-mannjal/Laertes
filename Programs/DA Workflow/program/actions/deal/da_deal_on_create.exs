# DA Deal - Application Creation (empty system stage). Runs when a Deal is created (proven 9 Oct 2026: the first-stage
# action runs at creation). Two system steps, so nobody types a Deal ID or moves the Deal by hand:
#   1. refresh the "Deal" dropdown in the two DA MetaFlows (intake and pool decision) from the live list of DA Deals;
#   2. move the new Deal into Pool Intake and run that stage's Insights.
# Uses undocumented Dash internals under the user's standing approval (STATUS, 9 Oct 2026): Dash.MetaFlows.update_meta_flow/2,
# the direct stage update (NetworkUtils.update_version + update_application) and Dash.Automation.Runner.run/2. Each step is
# wrapped so a failure only logs; the Deal itself is never blocked.

deal_product_id = "03bc0761-cb2a-46b2-9a93-4ddd0b9dfa9b"
meta_flow_ids = [
  "79e08e87-2dad-42d5-973b-c1b2fb24f930",
  "da7b7b11-5e7f-4cca-823f-63339da6c74a"
]
deal = info.application
deal_id = deal.id
deal_code = to_string(deal.lender_unique_id)

# 1. Dropdown refresh: every active, non-archived DA Deal, newest first, plus this one (it may not be listed yet).
refresh_dropdowns = fn ->
  codes =
    case Dash.Applications.list_applications(%{filters: [%{field: :status, op: :==, value: "Active"}], page_size: 1000}) do
      {:ok, {apps, _}} ->
        apps
        |> Enum.filter(fn a -> to_string(a.product_id) == deal_product_id and a.archived != true end)
        |> Enum.sort_by(fn a -> to_string(a.inserted_at) end, :desc)
        |> Enum.map(fn a -> to_string(a.lender_unique_id) end)
      _ -> []
    end
  codes = Enum.uniq([deal_code | codes]) |> Enum.reject(&(&1 == ""))

  Enum.each(meta_flow_ids, fn id ->
    try do
      mf = Dash.MetaFlows.get_meta_flow!(id)
      cfg = mf.config || %{}
      key = if Map.has_key?(cfg, "input_spec"), do: "input_spec", else: :input_spec
      spec =
        Enum.map(Map.get(cfg, key) || [], fn
          [kind, "deal" = gid, label, fields] ->
            [kind, gid, label, Enum.map(fields, fn
              ["deal_code", flabel, _type] -> ["deal_code", flabel, ["options", codes]]
              other -> other
            end)]
          other -> other
        end)
      Dash.MetaFlows.update_meta_flow(mf, %{config: Map.put(cfg, key, spec)})
    rescue
      e -> :logger.warning("DA deal on-create: dropdown refresh failed for #{id}: #{Exception.message(e)}")
    end
  end)
end

# 2. Move the Deal out of the empty first stage, a moment after creation has finished saving.
move_to_pool_intake = fn ->
  try do
    current = Dash.Applications.get_application!(deal_id)
    if to_string(Dash.Applications.get_current_stage(current)) == "Application Creation" do
      Dash.NetworkUtils.update_version(
        fn current_product ->
          app = Dash.Applications.get_application!(deal_id)
          meta = %{"user" => "DA system", "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second), "application_status" => app.status,
            "user_meta" => %{"name" => "DA system", "email" => "", "id" => nil, "mobile" => "", "organisation" => "Mannjal"}}
          stages_meta = Map.put((if is_map(app.stages_meta), do: app.stages_meta, else: %{}), "Application Creation", meta)
          Dash.Applications.change_application(app, %{"completed_stage" => "Application Creation", "stages_meta" => stages_meta, "version" => current_product.version})
          |> Ecto.Changeset.put_change(:completed_stage, "Application Creation")
          |> Ecto.Changeset.put_change(:stages_meta, stages_meta)
          |> Dash.Applications.update_application()
        end,
        deal_product_id,
        :application_only
      )
      Dash.Automation.Runner.run(deal_id, "Pool Intake")
    end
  rescue
    e -> :logger.warning("DA deal on-create: move to Pool Intake failed for #{deal_code}: #{Exception.message(e)}")
  end
end

Task.start(fn ->
  refresh_dropdowns.()
  Process.sleep(3000)
  move_to_pool_intake.()
end)

info
