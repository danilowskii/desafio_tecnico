# Step 3 — A Sala de Controle (LiveView & Design System)

## O que foi implementado

- Dashboard em tempo real via Phoenix LiveView
- Endpoint HTTP `POST /api/ingest` para receber pulsos dos sensores
- Componente HEEx reutilizável `NodeCard` para exibição de cada nó
- Tema escuro com indicadores visuais por status (ok / warning / critical)
- Integração PubSub → LiveView para atualização instantânea sem F5

## Arquitetura do fluxo de leitura

```mermaid
graph LR
    Sensor -->|POST /api/ingest| IngestController
    IngestController --> TelemetryServer
    TelemetryServer -->|atualiza| ETS
    TelemetryServer -->|broadcast| PubSub
    PubSub -->|handle_info| DashboardLive
    DashboardLive -->|relê ETS| TelemetryServer
    DashboardLive -->|diff via WebSocket| Browser
```

## Arquivos criados

### `router.ex` (modificado)

- Adicionada rota `POST /api/ingest` no pipeline `:api`
- Adicionada rota LiveView `GET /dashboard` dentro do
  `live_session :require_authenticated_user`
- Os dois pipelines são intencionalmente separados:
  sensores não têm sessão nem cookies, usar `:browser`
  quebraria a ingestão por bloqueio CSRF

---

### `controllers/ingest_controller.ex`

Responsável por receber o pulso HTTP do sensor e
repassar para o domínio de telemetria.

**Função `create/2`**

- Recebe `conn` e os parâmetros do body via pattern matching
- O pattern matching na assinatura já valida que
  `machine_identifier`, `status` e `payload` existem —
  se qualquer campo faltar, o Phoenix retorna 400 automaticamente
- Chama `TelemetryServer.ingest/3` repassando os dados
- Retorna `%{ok: true}` como JSON

---

### `live/dashboard_live/index.ex`

O cérebro do dashboard. Gerencia o estado da interface
no servidor via LiveView.

**`mount/3`**

- É chamado **duas vezes**: primeiro no render estático
  (HTTP) e depois quando o WebSocket conecta
- O `connected?(socket)` protege a subscrição PubSub —
  só se inscreve quando o WebSocket está ativo
- Fora do `if`: busca os dados do ETS via
  `TelemetryServer.list_all_states()` e atribui ao socket
- O `assign(socket, nodes: nodes)` disponibiliza
  `@nodes` automaticamente no template `.heex`

**`handle_info/2`**

- Recebe as mensagens do PubSub quando um novo pulso chega
- Retorna `{:noreply, socket}` porque o LiveView já está
  vivo — não há ninguém esperando resposta, só uma
  atualização de estado
- Em vez de aplicar o diff do payload recebido, relê o
  ETS completo via `list_all_states()` — garante
  consistência quando múltiplos eventos chegam simultâneos
- O ETS é memória pura, a leitura custa microssegundos

---

### `live/dashboard_live/index.html.heex`

Template do dashboard. Recebe `@nodes` via assigns do socket.

- Grid responsivo com Tailwind puro — 1 coluna no mobile,
  até 4 colunas em telas grandes
- Cada node renderizado via `<.card node={node} />`
- Tema escuro com cores por status:
  verde (ok), amarelo (warning), vermelho pulsante (critical)

---

### `components/node_card.ex`

Componente HEEx reutilizável

**`card/1`**

- Recebe `assigns` como único argumento
- `@node` dentro do componente vem de fora via
  `<.card node={node} />`
- Lógica de cor encapsulada no componente, fora do template
- Itera `@node.payload` com `for {key, value} <- @node.payload`
  exibindo cada métrica como linha da tabela

## Decisões arquiteturais

### Backend-Driven UI

O estado do dashboard vive no servidor, não no browser.
O LiveView envia apenas o diff HTML via WebSocket.

### Por que reler o ETS no handle_info?

Quando um evento chega via PubSub, o LiveView não aplica
o diff do payload recebido. Em vez disso, relê o estado
completo do ETS. Motivo: múltiplos eventos podem chegar
simultaneamente. Reler garante consistência sem gerenciar
fila de atualizações manualmente.

### Status definido pelo sensor

O W-Core não aplica regras de negócio sobre os dados.
O status (ok/warning/critical) é enviado pelo próprio
Edge Device, que conhece os thresholds do seu domínio.
Isso mantém o motor agnóstico ao tipo de planta industrial.

### Separação de pipelines

O endpoint `/api/ingest` usa o pipeline `:api`
(sem CSRF, sem sessão).
O dashboard usa o pipeline `:browser`
(com autenticação, sessão, LiveView).
Sensores não têm cookies — misturar os pipelines
quebraria a ingestão.

## Trade-offs

| Decisão                        | Vantagem                        |
| ------------------------------ | ------------------------------- |
| Reler ETS no handle_info       | Consistência garantida          |
| Status vindo do sensor         | Motor agnóstico ao domínio      |
| Componente HEEx isolado        | Reutilizável e testável         |
| Pipeline :api sem autenticação | Sensores não precisam de sessão |
