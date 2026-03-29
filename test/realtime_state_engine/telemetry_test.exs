defmodule RealtimeStateEngine.TelemetryTest do
  use RealtimeStateEngine.DataCase

  alias RealtimeStateEngine.Telemetry
  alias RealtimeStateEngine.Telemetry.Node
  alias RealtimeStateEngine.Telemetry.NodeMetric

  import RealtimeStateEngine.TelemetryFixtures

  describe "nodes" do
    @invalid_attrs %{machine_identifier: nil, location: nil}

    test "list_nodes/0 returns all nodes" do
      node = node_fixture()
      assert Telemetry.list_nodes() == [node]
    end

    test "get_node!/1 returns the node with given id" do
      node = node_fixture()
      assert Telemetry.get_node!(node.id) == node
    end

    test "create_node/1 with valid data creates a node" do
      valid_attrs = %{
        machine_identifier: "some_identifier",
        location: "some_location"
      }

      assert {:ok, %Node{} = node} = Telemetry.create_node(valid_attrs)
      assert node.machine_identifier == "some_identifier"
      assert node.location == "some_location"
    end

    test "create_node/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Telemetry.create_node(@invalid_attrs)
    end

    test "update_node/2 with valid data updates the node" do
      node = node_fixture()
      update_attrs = %{machine_identifier: "updated_id", location: "updated_loc"}

      assert {:ok, %Node{} = node} = Telemetry.update_node(node, update_attrs)
      assert node.machine_identifier == "updated_id"
      assert node.location == "updated_loc"
    end

    test "delete_node/1 deletes the node" do
      node = node_fixture()
      assert {:ok, %Node{}} = Telemetry.delete_node(node)
      assert_raise Ecto.NoResultsError, fn -> Telemetry.get_node!(node.id) end
    end

    test "change_node/1 returns a node changeset" do
      node = node_fixture()
      assert %Ecto.Changeset{} = Telemetry.change_node(node)
    end
  end

  describe "node_metrics" do
    test "list_node_metrics/0 returns all node_metrics" do
      node = node_fixture()
      node_metric = node_metric_fixture(node.id)

      assert Telemetry.list_node_metrics()
             |> Enum.map(
               &%{
                 &1
                 | node: %Ecto.Association.NotLoaded{
                     __cardinality__: :one,
                     __field__: :node,
                     __owner__: RealtimeStateEngine.Telemetry.NodeMetric
                   }
               }
             ) == [node_metric]
    end

    test "create_node_metric/1 (via upsert) creates a node_metric" do
      node = node_fixture()

      valid_attrs = %{
        node_id: node.id,
        status: "online",
        total_events_processed: 42,
        last_payload: %{},
        last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:ok, %NodeMetric{} = node_metric} = Telemetry.upsert_node_metric(valid_attrs)
      assert node_metric.status == "online"
      assert node_metric.total_events_processed == 42
    end

    test "delete_node_metric/1 deletes the node_metric" do
      node = node_fixture()
      node_metric = node_metric_fixture(node.id)
      assert {:ok, %NodeMetric{}} = Telemetry.delete_node_metric(node_metric)
      assert Telemetry.list_node_metrics() == []
    end
  end
end
