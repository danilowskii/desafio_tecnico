defmodule RealtimeStateEngine.TelemetryFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `RealtimeStateEngine.Telemetry` context.
  """

  @doc """
  Generate a node.
  """
  def node_fixture(scope, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
         location: "some  location",
         machine_identifier: "some  machine_identifier"
      })

    {:ok, node} = RealtimeStateEngine.Telemetry.create_node(scope, attrs)
    node
  end

  @doc """
  Generate a node_metric.
  """
  def node_metric_fixture(scope, attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
         last_payload: %{},
         last_seen_at: ~U[2026-03-27 17:52:00Z],
         status: "some  status",
         total_events_processed: 42
      })

    {:ok, node_metric} = RealtimeStateEngine.Telemetry.create_node_metric(scope, attrs)
    node_metric
  end
end
