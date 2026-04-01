defmodule RealtimeStateEngineWeb.DashboardLive.Index do
  use RealtimeStateEngineWeb, :live_view
  import RealtimeStateEngineWeb.NodeCard

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(RealtimeStateEngine.PubSub, "telemetry:updates")
    end

    nodes = RealtimeStateEngine.Telemetry.TelemetryServer.list_all_states()

    {:ok, assign(socket, nodes: nodes)}
  end

  @impl true
  def handle_info({:telemetry_update, _node_id, _status, _payload}, socket) do
    nodes = RealtimeStateEngine.Telemetry.TelemetryServer.list_all_states()

    {:noreply, assign(socket, nodes: nodes)}
  end
end
