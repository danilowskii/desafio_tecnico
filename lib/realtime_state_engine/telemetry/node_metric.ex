defmodule RealtimeStateEngine.Telemetry.NodeMetric do
  use Ecto.Schema
  import Ecto.Changeset

  schema "node_metrics" do
    field :status, :string, default: "unknown"
    field :total_events_processed, :integer, default: 0
    field :last_payload, :map
    field :last_seen_at, :utc_datetime


    belongs_to :node, RealtimeStateEngine.Telemetry.Node


    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(node_metric, attrs) do
    node_metric

    |> cast(attrs, [:status, :total_events_processed, :last_payload, :last_seen_at, :node_id])
    |> validate_required([:node_id])
    |> validate_inclusion(:status, ["online", "offline", "warning", "unknown"])
    |> foreign_key_constraint(:node_id)
  end
end
