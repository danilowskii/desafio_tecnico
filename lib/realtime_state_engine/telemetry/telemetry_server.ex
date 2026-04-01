defmodule RealtimeStateEngine.Telemetry.TelemetryServer do
  use GenServer

  # Essa função é para iniciar o GenServer,nomeamos como o modulo TelemetryServer para facilitar futuras chamadas.
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  # Isso é para criar a tabela ETS para armazenar os dados de telemetria. A tabela é nomeada, pública e do tipo set, o que significa que cada chave só pode ter um valor associado.
  def init(_opts) do
    :ets.new(:w_core_telemetry_cache, [:named_table, :public, :set])
    {:ok, %{node_cache: %{}}}
  end

  # Essa função recebe um ping de um node com os dados, e armazena em uma tabela ETS. A função cast apenas recebe os pings sem precisar responder.
  def ingest(node_id, status, payload) do
    GenServer.cast(__MODULE__, {:ingest, node_id, status, payload})
  end

  def ping do
    GenServer.call(__MODULE__, :ping)
  end

  @impl true
  def handle_call(:ping, _from, state) do
    {:reply, :pong, state}
  end

  # Processo para inserir uma tupla no ETS com os dados. O GenServer não precisa responder essa operação, por isso retorna noreply.
  @impl true
  def handle_cast({:ingest, machine_id, status, payload}, state) do
    # Verifica se existe um node, se nao existir cria um

    {node_id, new_cache} =
      case Map.get(state.node_cache, machine_id) do
        nil ->
          {:ok, node} = RealtimeStateEngine.Telemetry.get_or_create_node(machine_id)
          {node.id, Map.put(state.node_cache, machine_id, node.id)}

        cached_id ->
          {cached_id, state.node_cache}
      end

    timestamp = DateTime.utc_now()
    node_db_id = node_id

    count =
      case :ets.lookup(:w_core_telemetry_cache, node_id) do
        [{^node_db_id, _, _, _, old_count, _}] -> old_count + 1
        [] -> 1
      end

    :ets.insert(
      :w_core_telemetry_cache,
      {node_id, machine_id, status, payload, count, timestamp}
    )

    # Aqui o Phoenix.PubSub é usado para transmitir a informação a todos o que assinam update, ex para o LiveView receber a info.
    Phoenix.PubSub.broadcast(
      RealtimeStateEngine.PubSub,
      "telemetry:updates",
      {:telemetry_update, node_id, status, payload}
    )

    {:noreply, %{state | node_cache: new_cache}}
  end

  def list_all_states do
    :ets.tab2list(:w_core_telemetry_cache)
    |> Enum.map(fn {_node_id, machine_identifier, status, payload, count, timestamp} ->
      %{
        machine_identifier: machine_identifier,
        status: status,
        payload: payload,
        count: count,
        timestamp: timestamp
      }
    end)
  end
end
