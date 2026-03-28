defmodule RealtimeStateEngine.Telemetry.NodeMetric do
  use Ecto.Schema
  import Ecto.Changeset

  schema "node_metrics" do
    field :status, :string
    field :total_events_processed, :integer
    field :last_payload, :map
    field :last_seen_at, :utc_datetime


    belongs_to :node, RealtimeStateEngine.Telemetry.Node
    field :user_id, :id

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(node_metric, attrs, user_scope) do
    node_metric

    |> cast(attrs, [:status, :total_events_processed, :last_payload, :last_seen_at, :node_id])
    |> validate_required([:status, :total_events_processed, :last_seen_at, :node_id])
    |> put_change(:user_id, user_scope.user.id)
  end
end
