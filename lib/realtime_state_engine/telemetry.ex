defmodule RealtimeStateEngine.Telemetry do
  @moduledoc """
  Contexto de Telemetria — gerencia o cadastro de sensores (Nodes)
  e o estado consolidado das métricas (NodeMetrics) no banco de dados.

  Este contexto é a camada de persistência. O fluxo quente de eventos
  passa pelo GenServer + ETS, não por aqui.
  """

  import Ecto.Query, warn: false
  alias RealtimeStateEngine.Repo
  alias RealtimeStateEngine.Telemetry.{Node, NodeMetric}

  # ---------------------------------------------------------------------------
  # NODES — Cadastro de sensores
  # ---------------------------------------------------------------------------

  @doc "Lista todos os sensores cadastrados."
  def list_nodes do
    Repo.all(Node)
  end

  def get_or_create_node(machine_identifier) do
    case get_node_by_identifier(machine_identifier) do
      nil -> create_node(%{machine_identifier: machine_identifier})
      node -> {:ok, node}
    end
  end

  @doc "Busca um sensor pelo ID. Lança exceção se não existir."
  def get_node!(id), do: Repo.get!(Node, id)

  @doc "Busca um sensor pelo machine_identifier."
  def get_node_by_identifier(machine_identifier) do
    Repo.get_by(Node, machine_identifier: machine_identifier)
  end

  @doc "Cria um novo sensor."
  def create_node(attrs \\ %{}) do
    %Node{}
    |> Node.changeset(attrs)
    |> Repo.insert()
  end

  @doc "Atualiza um sensor existente."
  def update_node(%Node{} = node, attrs) do
    node
    |> Node.changeset(attrs)
    |> Repo.update()
  end

  @doc "Remove um sensor."
  def delete_node(%Node{} = node) do
    Repo.delete(node)
  end

  @doc "Retorna um changeset vazio para formulários."
  def change_node(%Node{} = node, attrs \\ %{}) do
    Node.changeset(node, attrs)
  end

  # ---------------------------------------------------------------------------
  # NODE METRICS — Estado consolidado de cada sensor
  # ---------------------------------------------------------------------------

  @doc "Lista todas as métricas com o sensor pré-carregado."
  def list_node_metrics do
    NodeMetric
    |> Repo.all()
    |> Repo.preload(:node)
  end

  @doc "Busca a métrica de um sensor específico pelo node_id."
  def get_node_metric_by_node(node_id) do
    Repo.get_by(NodeMetric, node_id: node_id)
  end

  @doc """
  Upsert do estado consolidado de um sensor.

  Chamado pelo Write-Behind Worker a cada flush do ETS para o SQLite.
  Se já existe uma métrica para esse node_id, atualiza. Se não, cria.
  """
  def upsert_node_metric(attrs) do
    %NodeMetric{}
    |> NodeMetric.changeset(attrs)
    |> Repo.insert(
      on_conflict:
        {:replace, [:status, :total_events_processed, :last_payload, :last_seen_at, :updated_at]},
      conflict_target: :node_id
    )
  end

  @doc "Retorna um changeset vazio para formulários."
  def change_node_metric(%NodeMetric{} = node_metric, attrs \\ %{}) do
    NodeMetric.changeset(node_metric, attrs)
  end

  def delete_node_metric(%NodeMetric{} = node_metric) do
    Repo.delete(node_metric)
  end
end
