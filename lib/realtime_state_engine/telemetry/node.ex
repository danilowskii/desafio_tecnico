defmodule RealtimeStateEngine.Telemetry.Node do
  use Ecto.Schema
  import Ecto.Changeset

  schema "nodes" do
    field :machine_identifier, :string
    field :location, :string

    has_one :node_metric, RealtimeStateEngine.Telemetry.NodeMetric

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(node, attrs) do
    node
    |> cast(attrs, [:machine_identifier, :location])
    |> validate_required([:machine_identifier])
    |> unique_constraint(:machine_identifier)
  end
end
