defmodule RealtimeStateEngine.Telemetry.WriteBehindWorker do
  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Isso inicia o GenServer, e agenda o primeiro flush.
  @impl true
  def init(_opts) do
    schedule_flush()
    {:ok, %{last_flush_at: nil, total_flushed: 0}}
  end

  # Função privada para agendar o proximo flush, a cada 5s
  defp schedule_flush() do
    Process.send_after(self(), :flush, 5_000)
  end

  # Recebe o flush, pega os dados do ETS e processa. Apos isso, agenda o proximo flush
  @impl true
  def handle_info(:flush, state) do
    new_state =
      case :ets.whereis(:w_core_telemetry_cache) do
        :undefined ->
          state

        _ ->
          entries = :ets.tab2list(:w_core_telemetry_cache)
          flush_entries(entries, state)
      end

    schedule_flush()
    {:noreply, new_state}
  end

  # Se a tabela estiver vazia, retorna apenas o estado atual
  defp flush_entries([], state), do: state

  # Processa as entradas do ETS, e atualiza no banco
  # No WriteBehindWorker.ex
  defp flush_entries(entries, state) do
    Enum.each(entries, fn {node_id, _machine_identifier, status, payload, count, timestamp} ->
      # Mude de: RealtimeStateEngine.Telemetry.upsert_node_metric(...)
      # Para:
      RealtimeStateEngine.Repo.insert!(
        %RealtimeStateEngine.Telemetry.NodeMetric{
          node_id: node_id,
          status: status,
          last_payload: payload,
          last_seen_at: DateTime.truncate(timestamp, :second),
          total_events_processed: count
        },
        on_conflict: {:replace, [:status, :total_events_processed, :last_payload, :last_seen_at]},
        conflict_target: :node_id
      )
    end)

    %{
      state
      | last_flush_at: DateTime.utc_now(),
        total_flushed: state.total_flushed + length(entries)
    }
  end

  def flush_sync do
    GenServer.call(__MODULE__, :flush_sync, 10_000)
  end

  @impl true
  def handle_call(:flush_sync, _from, state) do
    entries = :ets.tab2list(:w_core_telemetry_cache)
    new_state = flush_entries(entries, state)
    IO.inspect(entries)
    {:reply, :ok, new_state}
  end
end
