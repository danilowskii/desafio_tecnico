# Step 4 — Simulação de Caos (Testes Rigorosos)

## O que foi implementado

- Teste unitário de ingestão simples (ETS → estado visível)
- Teste de integração com 100.000 eventos concorrentes
- Prova de ausência de condição de corrida via contagem exata
- Prova de sincronização fiel ETS → SQLite campo a campo
- Documentação do comportamento de serialização JSON no boundary ETS/SQLite

## Arquitetura do fluxo sob teste

```mermaid
graph LR
    Tasks -->|100k chamadas simultâneas| TelemetryServer
    TelemetryServer -->|atomic insert| ETS
    ETS -->|flush_sync| WriteBehindWorker
    WriteBehindWorker -->|upsert| SQLite
    Teste -->|list_all_states| ETS
    Teste -->|Repo.get_by| SQLite
    Teste -->|assert campo a campo| Prova
```

## Arquivo de teste

### `test/realtime_state_engine/telemetry/telemetry_server_test.exs`

---

### Setup

O sandbox é colocado em **shared mode** em vez do default (checkout individual).

Motivo: o teste dispara 100.000 `Task.async` — cada Task roda em um processo
separado. No modo padrão, cada processo precisaria de um `allow` explícito para
usar a conexão do banco. No shared mode, qualquer processo filho herda o acesso
automaticamente, sem boilerplate.

---

### Teste 1 — ingestão simples

Ingere um único evento e verifica que ele aparece no ETS com o status correto.

O `ping/0` é uma chamada síncrona (`GenServer.call`) usada como barreira —
garante que o `cast` de ingestão foi processado antes das asserções.
Sem ele, as asserções poderiam rodar antes do `handle_cast` terminar.

---

### Teste 2 — integração com 100.000 eventos concorrentes

#### Preparação do estado

O node é criado explicitamente antes da carga para que o `node.id` real do banco
seja conhecido. Sem isso, o teste dependeria de uma lookup posterior que poderia
retornar dados de outro teste rodando em paralelo.

As métricas e a entrada ETS são limpas para garantir que a contagem começa
do zero — sem ruído de testes anteriores.

#### Carga concorrente

100.000 Tasks são criadas simultaneamente e todas disparam `ingest` para o mesmo
`machine_id`. O `Task.await_many` bloqueia até que todas completem ou o timeout
de 30s estoure.

O TelemetryServer é um GenServer com mailbox serializado — os 100.000 `cast`
entram na fila e são processados um a um. A contagem no ETS é incrementada a
cada `handle_cast`, sem locks explícitos e sem condição de corrida possível.

#### Flush e verificação

O `ping` drena o mailbox do TelemetryServer. O `flush_sync` é uma chamada
síncrona ao WriteBehindWorker que força o upsert imediato no SQLite, sem esperar
o ciclo automático de 5 segundos.

Com o flush concluído, o teste lê o estado do ETS via `list_all_states` e o
estado do SQLite via `Repo.get_by`, e compara campo a campo.

## O que cada asserção prova

| Asserção                                               | O que prova                                                           |
| ------------------------------------------------------ | --------------------------------------------------------------------- |
| `ets_entry.count == total`                             | Nenhum evento foi perdido no ETS — sem race condition no incremento   |
| `metric.total_events_processed == ets_entry.count`     | O WriteBehindWorker copiou a contagem correta para o SQLite           |
| `metric.status == ets_entry.status`                    | O status foi sincronizado fielmente                                   |
| `metric.last_payload == normalize.(ets_entry.payload)` | O payload foi sincronizado fielmente, respeitando a serialização JSON |

## Decisões arquiteturais

### Por que GenServer serializa sem race condition?

O `TelemetryServer` processa uma mensagem por vez — o mailbox é uma fila FIFO.
Mesmo com 100.000 processos enviando simultaneamente, cada `handle_cast` executa
em exclusão mútua. Não há necessidade de mutex, lock ou operação atômica manual:
a própria arquitetura de atores do BEAM garante isso estruturalmente.

### Por que flush_sync em vez de esperar o ciclo?

O WriteBehindWorker faz flush a cada 5 segundos via timer interno. Em um teste,
esperar 5 segundos seria frágil e lento. O `flush_sync` expõe um `handle_call`
que executa o mesmo código de flush de forma síncrona e imediata, tornando o
teste determinístico.

### O boundary ETS → SQLite e a serialização JSON

O ETS armazena mapas Elixir com chaves atom. O SQLite persiste esse valor
serializado como JSON e, ao ler de volta via Ecto, o JSON é deserializado com
chaves string. Isso não é um bug — é o comportamento esperado do boundary entre
memória Elixir e persistência JSON. O teste normaliza o payload do ETS para o
mesmo formato que o banco devolve antes de comparar, sem alterar o comportamento
de produção.

### Por que list_all_states lê direto do ETS?

`list_all_states/0` acessa a tabela ETS diretamente, sem passar pelo GenServer.
Isso é seguro porque a tabela foi criada com `:public`, permitindo leitura de
qualquer processo. O custo é microssegundos independentemente do volume de dados.

## Trade-offs

| Decisão                             | Vantagem                                                       |
| ----------------------------------- | -------------------------------------------------------------- |
| Sandbox em shared mode              | Tasks herdam conexão sem `allow` explícito                     |
| flush_sync exposto no Worker        | Testes determinísticos sem sleeps                              |
| GenServer mailbox como serialização | Race condition impossível por design                           |
| normalize no teste, não na produção | Produção não paga custo de conversão desnecessário             |
| Comparação campo a campo            | Prova que a sincronização é fiel, não apenas que "algo chegou" |
