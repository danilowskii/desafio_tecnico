# W-Core — Motor de Estado de Telemetria Industrial em Tempo Real

> Sistema de missão crítica para ingestão, processamento e visualização de eventos de sensores industriais em tempo real. Construído puramente na BEAM, sem dependências externas de cache ou mensageria.

![Elixir](https://img.shields.io/badge/Elixir-1.18.3-purple?logo=elixir)
![Phoenix](https://img.shields.io/badge/Phoenix-LiveView-orange?logo=phoenixframework)
![SQLite](https://img.shields.io/badge/Database-SQLite-blue?logo=sqlite)
![CI](https://img.shields.io/github/actions/workflow/status/SEU_USER/SEU_REPO/ci.yml?label=CI&logo=github)
![Tests](https://img.shields.io/badge/Tests-123%20passing-brightgreen)

---

## O Problema

A "Planta 42" opera 24/7 com milhares de sensores industriais enviando pulsos de telemetria a cada poucos segundos. O sistema legado sofria com:

- **Lock constante** no banco de dados por excesso de escritas simultâneas
- **Atraso de minutos** nos painéis de operação — inaceitável para missão crítica
- **Falsos positivos** paralisando a produção por dados desatualizados

## A Solução

W-Core substitui o gargalo com uma arquitetura de duas camadas:

- **Camada quente (ETS):** absorve o tsunami de eventos em memória, com latência de microssegundos
- **Camada fria (SQLite):** persistência assíncrona via Write-Behind Worker, sem travar o fluxo principal
- **Interface reativa (LiveView):** a tela pisca em tempo real na falha de uma máquina, sem polling, sem API JSON

```
Sensor → POST /api/ingest → GenServer → ETS → PubSub → LiveView → Operador
                                          ↓
                                   WriteBehindWorker → SQLite
```

---

## Stack

| Camada         | Tecnologia         | Por quê                                          |
| -------------- | ------------------ | ------------------------------------------------ |
| Linguagem      | Elixir 1.18 + OTP  | Concorrência massiva, tolerância a falhas nativa |
| Web            | Phoenix LiveView   | UI reativa server-side, zero JS customizado      |
| Cache          | Erlang ETS         | Memória nativa da VM, sem rede, sem serialização |
| Banco          | SQLite (Ecto)      | Edge computing — sem dependências externas       |
| Autenticação   | phx.gen.auth       | Magic link + senha, gerado pelo framework        |
| Infraestrutura | Docker multi-stage | Imagem mínima, pronta para deploy em Edge        |

---

## Arquitetura

```mermaid
graph TD
    subgraph "Ingestão"
        Sensor -->|POST /api/ingest| IngestController
        IngestController --> TelemetryServer
    end

    subgraph "Camada Quente"
        TelemetryServer -->|:ets.insert| ETS[ETS :w_core_telemetry_cache]
        TelemetryServer -->|broadcast| PubSub
    end

    subgraph "Camada Fria"
        WriteBehindWorker -->|upsert a cada 5s| SQLite
        ETS -->|tab2list| WriteBehindWorker
    end

    subgraph "Interface"
        PubSub -->|handle_info| DashboardLive
        DashboardLive -->|relê ETS| TelemetryServer
        DashboardLive -->|diff via WebSocket| Browser
    end

    subgraph "Supervisão"
        Supervisor --> TelemetryServer
        Supervisor --> WriteBehindWorker
        Supervisor --> Endpoint
    end
```

---

## Funcionalidades

- **Dashboard em tempo real** — cards de status com cores e animação pulse em estado crítico
- **Ingestão via HTTP** — endpoint REST para sensores enviarem pulsos
- **Write-Behind Pattern** — ETS absorve picos, SQLite sincroniza de forma assíncrona
- **Autenticação completa** — registro, login, magic link, sessão segura
- **Supervision Tree** — processos reiniciam automaticamente em caso de falha
- **Testes de caos** — 10.000 eventos concorrentes com asserções de consistência

---

## Pré-requisitos

- [Elixir 1.18+](https://elixir-lang.org/install.html)
- [Erlang/OTP 27+](https://www.erlang.org/downloads)
- [Docker](https://docs.docker.com/get-docker/) (opcional, para rodar em container)

Recomendado: usar [asdf](https://asdf-vm.com/) para gerenciar versões.

```bash
asdf install erlang 27.3
asdf install elixir 1.18.3
```

---

## Instalação Local

```bash
# Clone o repositório
git clone https://github.com/SEU_USER/realtime_state_engine.git
cd realtime_state_engine

# Instala dependências
mix deps.get

# Cria e migra o banco
mix ecto.create
mix ecto.migrate

# Inicia o servidor
mix phx.server
```

Acesse: [http://localhost:4000](http://localhost:4000)

Crie sua conta em `/users/register` e acesse o dashboard em `/dashboard`.

---

## Testando a Ingestão

Com o servidor rodando, simule um sensor via curl:

```bash
# Status ok
curl -X POST http://localhost:4000/api/ingest \
  -H "Content-Type: application/json" \
  -d '{"machine_identifier": "FORNO-01", "status": "ok", "payload": {"temp": 45}}'

# Status warning
curl -X POST http://localhost:4000/api/ingest \
  -H "Content-Type: application/json" \
  -d '{"machine_identifier": "FORNO-02", "status": "warning", "payload": {"temp": 78}}'

# Status critical
curl -X POST http://localhost:4000/api/ingest \
  -H "Content-Type: application/json" \
  -d '{"machine_identifier": "FORNO-03", "status": "critical", "payload": {"temp": 99}}'
```

O dashboard atualiza em tempo real sem recarregar a página.

---

## Via Docker

```bash
# Build da imagem
docker build -t w-core .

# Execução
docker run -it \
  -p 4001:4000 \
  -v $(pwd):/app/db \
  -e SECRET_KEY_BASE="$(mix phx.gen.secret)" \
  -e PHX_SERVER=true \
  w-core
```

Acesse: [http://localhost:4001](http://localhost:4001)

> O banco SQLite é persistido via volume no diretório atual. Pode ser inspecionado com DB Browser for SQLite ou extensão do VS Code.

---

## Testes

```bash
mix test
```

### Métricas

| Categoria               | Total   |
| ----------------------- | ------- |
| Testes passando         | **123** |
| Falhas                  | **0**   |
| Tempo médio de execução | ~9s     |

### Cobertura por domínio

| Domínio                   | Testes |
| ------------------------- | ------ |
| Accounts (autenticação)   | 38     |
| UserAuth (sessão/cookies) | 29     |
| LiveView (interface)      | 28     |
| TelemetryServer (OTP/ETS) | 2      |
| Controllers               | 10     |
| Outros                    | 16     |

### Teste de Caos

O teste de integração injeta **10.000 eventos concorrentes** e prova via asserções:

```
✓ ETS não perdeu nenhum evento (count == 10_000)
✓ Sem condição de corrida (GenServer serializa via ping/call)
✓ SQLite sincronizou corretamente via Write-Behind
```

---

## CI

O projeto utiliza GitHub Actions com pipeline automático em cada push e pull request.

```yaml
# .github/workflows/ci.yml
- Checkout do código
- Setup Elixir + Erlang via ASDF
- Cache de dependências
- mix deps.get
- mix compile --warnings-as-errors
- mix test
```

O badge de CI no topo deste README reflete o estado atual da branch `main`.

---

## Estrutura do Projeto

```
lib/
├── realtime_state_engine/
│   ├── accounts/           # Domínio de autenticação (phx.gen.auth)
│   ├── telemetry/
│   │   ├── telemetry_server.ex     # GenServer principal de ingestão
│   │   ├── write_behind_worker.ex  # Worker assíncrono de persistência
│   │   ├── node.ex                 # Schema Ecto — sensores
│   │   └── node_metric.ex          # Schema Ecto — estado consolidado
│   └── telemetry.ex        # Contexto público do domínio
├── realtime_state_engine_web/
│   ├── components/
│   │   └── node_card.ex    # Componente HEEx reutilizável
│   ├── controllers/
│   │   └── ingest_controller.ex    # Endpoint REST de ingestão
│   └── live/
│       └── dashboard_live/ # Dashboard em tempo real
docs/
└── drafts/
    ├── step-1-foundation.md
    ├── step-2-otp-ets.md
    ├── step-3-liveview-ds.md
    ├── step-4-tests.md
    └── step-5-infra-arch.md
```

---

## Documentação de Arquitetura

Cada passo de evolução do projeto está documentado em `/docs/drafts/`, incluindo decisões arquiteturais, trade-offs e diagramas.

| Documento               | Conteúdo                                 |
| ----------------------- | ---------------------------------------- |
| `step-1-foundation.md`  | Fundação, SQLite, autenticação, domínios |
| `step-2-otp-ets.md`     | GenServer, ETS, Write-Behind Pattern     |
| `step-3-liveview-ds.md` | LiveView, PubSub, componentes HEEx       |
| `step-4-tests.md`       | Testes unitários e simulação de caos     |
| `step-5-infra-arch.md`  | Docker, releases, infraestrutura Edge    |

---

## Decisões Arquiteturais Principais

**Por que ETS em vez de Redis?**
ETS roda dentro da própria VM Erlang — sem latência de rede, sem serialização, sem processo externo para gerenciar. Para Edge Computing, eliminar dependências externas é obrigatório.

**Por que Write-Behind em vez de escrita direta?**
SQLite não é otimizado para milhares de escritas por segundo. O Write-Behind absorve os picos no ETS e persiste em lote, desacoplando o throughput de ingestão da capacidade do banco.

**Por que LiveView em vez de API + React?**
O estado vive no servidor. O LiveView envia apenas o diff HTML via WebSocket — sem gerenciamento de estado no cliente, sem race conditions de UI, sem chamadas de API.

**Por que o status vem do sensor?**
O W-Core é um motor de estado agnóstico ao domínio industrial. Os thresholds variam por tipo de máquina e planta — delegar essa decisão ao Edge Device mantém o motor genérico e reutilizável.

---
