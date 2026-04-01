defmodule RealtimeStateEngine.Telemetry.TelemetryTest do
  use ExUnit.Case, async: false

  alias RealtimeStateEngine.Telemetry.TelemetryServer

  setup do
    # Faz o checkout normal
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(RealtimeStateEngine.Repo)

    # MUDA PARA SHARED MODE: Isso permite que qualquer processo (Worker, Tasks, etc)
    # use a conexão do teste sem precisar de allow explícito.
    Ecto.Adapters.SQL.Sandbox.mode(RealtimeStateEngine.Repo, {:shared, self()})

    :ok
  end

  test "ingere um evento e persiste no ETS" do
    TelemetryServer.ingest("TESTE-01", "ok", %{temp: 42})

    TelemetryServer.ping()

    nodes = TelemetryServer.list_all_states()
    node = Enum.find(nodes, fn node -> node.machine_identifier == "TESTE-01" end)

    assert node != nil, "Node não encontrado no ETS"
    assert node.status == "ok"
  end

  test "ingere 10.000 eventos concorrentes sem perder a contagem" do
    machine_id = "CAOS-#{:erlang.unique_integer([:positive])}"
    total = 100_000

    # 1. Cria o node e pega o ID REAL do banco para este teste
    {:ok, node} = RealtimeStateEngine.Telemetry.get_or_create_node(machine_id)

    # 2. Limpa apenas as métricas, deixa o Node lá
    RealtimeStateEngine.Repo.delete_all(RealtimeStateEngine.Telemetry.NodeMetric)

    # 3. Limpa o ETS para o ID que acabamos de criar
    :ets.delete(:w_core_telemetry_cache, node.id)

    # 4. Carga
    1..total
    |> Enum.map(fn _ ->
      Task.async(fn ->
        TelemetryServer.ingest(machine_id, "ok", %{temp: 42})
      end)
    end)
    |> Task.await_many(30_000)

    TelemetryServer.ping()

    # O flush_sync agora vai encontrar o node_id correto no ETS
    RealtimeStateEngine.Telemetry.WriteBehindWorker.flush_sync()

    # Estado vivo no ETS
    ets_nodes = TelemetryServer.list_all_states()
    ets_entry = Enum.find(ets_nodes, fn n -> n.machine_identifier == machine_id end)

    # Estado persistido no SQLite
    metric =
      RealtimeStateEngine.Repo.get_by(RealtimeStateEngine.Telemetry.NodeMetric, node_id: node.id)

    normalize = fn map ->
      map |> Jason.encode!() |> Jason.decode!()
    end

    # Prova 1: ETS não perdeu nenhum evento
    assert metric != nil, "Métrica não encontrada para o node_id #{node.id}"

    assert ets_entry.count == total,
           "ETS perdeu eventos: esperado #{total}, got #{ets_entry.count}"

    # Prova 2: SQLite sincronizou fielmente o ETS
    assert metric.total_events_processed == ets_entry.count
    assert metric.status == ets_entry.status
    assert metric.last_payload == normalize.(ets_entry.payload)
  end
end
