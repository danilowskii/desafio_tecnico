# Step 2 — O Coração da Usina (OTP & ETS)

## O que foi implementado

- `TelemetryServer` — GenServer responsável por receber eventos de sensores,
  persistir no ETS e notificar o LiveView via PubSub
- `WriteBehindWorker` — GenServer responsável por fazer o flush periódico
  do ETS para o SQLite a cada 5 segundos
- Mecanismo de `get_or_create_node` — garante que nenhum evento é perdido,
  mesmo que o sensor ainda não esteja cadastrado no banco
- Ambos os processos registrados na Supervision Tree do `application.ex`

## Arquitetura atual

```mermaid
graph TD
    A[Sensor envia pulso] --> B[TelemetryServer handle_cast]
    B --> C{Node existe no banco?}
    C -->|Não| D[Cria Node no SQLite]
    C -->|Sim| E[Usa Node existente]
    D --> F[Insere estado no ETS]
    E --> F
    F --> G[Broadcast via PubSub]
    G --> H[LiveView atualiza tela]
    F --> I[WriteBehindWorker a cada 5s]
    I --> J[Upsert em lote no SQLite]
```

## O que mudou na arquitetura

O sistema passou a ter duas camadas de estado bem definidas:

- **Camada quente (ETS):** absorve o tsunami de eventos em memória,
  com acesso em microssegundos e sem risco de lock no banco
- **Camada fria (SQLite):** recebe o estado consolidado a cada 5 segundos
  via upsert em lote, garantindo persistência sem gargalo de I/O

## Trade-offs e decisões

### Por que `handle_cast` e não `handle_call`?

O `handle_cast` é assíncrono — o sensor envia o evento e não espera resposta.
Com milhares de sensores enviando pulsos por segundo, usar `handle_call`
(síncrono) criaria uma fila gigante e travaria o sistema. O `cast` garante
velocidade máxima de ingestão.

### Por que ETS e não salvar direto no SQLite?

O SQLite não suporta milhares de escritas concorrentes por segundo — ele
sofre lock de escrita. O ETS é um store em memória dentro da própria VM
Erlang, sem rede e sem serialização. A escrita é praticamente instantânea.
O Write-Behind resolve a persistência de forma assíncrona e em lote.

### Tipo de tabela ETS — por que `:set`?

Usamos `:set` porque cada sensor tem um identificador único (`node_id`).
Não queremos acumular histórico no cache — queremos sempre o estado mais
recente. O `:set` garante que cada chave tem exatamente um valor, e uma
nova inserção sobrescreve a anterior.

### Por que `get_or_create_node`?

Um sensor pode enviar seu primeiro pulso antes de ser cadastrado
manualmente no sistema. Em vez de rejeitar o evento e perder dados,
criamos o registro do sensor automaticamente no momento da primeira
ingestão. Nenhum evento é descartado.

### Write-Behind — como o Worker sabe quando acordar?

O `WriteBehindWorker` usa `Process.send_after(self(), :flush, 5_000)`
para mandar uma mensagem `:flush` para si mesmo a cada 5 segundos.
Quando a mensagem chega, o `handle_info` executa o flush e agenda
o próximo. É um ciclo infinito e autossustentável.
