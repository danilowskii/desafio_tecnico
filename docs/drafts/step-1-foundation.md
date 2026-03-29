# Step 1 — Fundação e Perímetro de Segurança

## O que foi implementado

- Projeto Phoenix criado com `--database sqlite3`
- Autenticação gerada via `phx.gen.auth Accounts User users`
- Contexto `Telemetry` criado com dois schemas: `Node` e `NodeMetric`
- Migrations limpas, sem acoplamento entre domínio de autenticação e telemetria
- Contexto `Telemetry` reescrito manualmente, removendo o `scope` de autorização por usuário

## Arquitetura atual

```mermaid
graph TD
    subgraph Banco SQLite
        U[users]
        UT[users_tokens]
        N[nodes]
        NM[node_metrics]
    end

    subgraph Contextos Elixir
        A[Accounts - gerado pelo phx.gen.auth]
        T[Telemetry - criado manualmente]
    end

    A --> U
    A --> UT
    T --> N
    T --> NM
    NM --> |FK node_id| N
```

## Decisões e Trade-offs

### Por que remover o `scope` do contexto Telemetry?

O `phx.gen.auth` gera um sistema de autorização baseado em `scope`
(cada recurso pertence a um usuário). Isso faz sentido para apps multi-tenant,
mas sensores industriais não pertencem a usuários — pertencem à planta.
Manter o `scope` criaria acoplamento desnecessário entre autenticação e telemetria.

### Por que `unique_index` em `machine_identifier`?

Cada sensor tem um identificador físico único (ex: `SENSOR-42-A`).
O índice único garante que não cadastramos o mesmo sensor duas vezes
e melhora performance nas buscas por identificador.

### Por que `upsert` em vez de `insert/update` separados no NodeMetric?

O Worker de Write-Behind não sabe se um sensor já tem registro no banco.
O `upsert` com `on_conflict` resolve isso atomicamente, evitando race conditions.

### Por que duas tabelas separadas (nodes + node_metrics)?

- `nodes` é cadastro estático — muda raramente
- `node_metrics` é estado dinâmico — atualizado a cada flush do ETS

  Separar permite atualizar o estado sem tocar no cadastro do sensor.
