require Logger

started_at = DateTime.utc_now() |> DateTime.truncate(:second)

Logger.info("Scheduled job started at #{DateTime.to_iso8601(started_at)}")

input = Map.put(input, :started_at, started_at)
