defmodule RealtimeStateEngine.TelemetryFixtures do
  @moduledoc """
  Helpers de teste para criar entidades do contexto Telemetry.
  """

  alias RealtimeStateEngine.Telemetry

  @doc "Cria um Node (sensor) com atributos padrão ou customizados."
  def node_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        machine_identifier: "SENSOR-#{System.unique_integer([:positive])}",
        location: "Planta 42 - Setor A"
      })

    {:ok, node} = Telemetry.create_node(attrs)
    node
  end

  @doc "Cria um NodeMetric vinculado a um Node existente."
  def node_metric_fixture(node_id, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        node_id: node_id,
        status: "online",
        total_events_processed: 0,
        last_payload: %{"temperature" => 72.5},
        last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    {:ok, node_metric} = Telemetry.upsert_node_metric(attrs)
    node_metric
  end
end
