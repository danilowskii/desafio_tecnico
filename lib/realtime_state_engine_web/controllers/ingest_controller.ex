defmodule RealtimeStateEngineWeb.IngestController do
  use RealtimeStateEngineWeb, :controller

  alias RealtimeStateEngine.Telemetry.TelemetryServer

  def create(conn, %{"machine_identifier" => node_id, "status" => status, "payload" => payload}) do
    TelemetryServer.ingest(node_id, status, payload)
    json(conn, %{ok: true})
  end
end
