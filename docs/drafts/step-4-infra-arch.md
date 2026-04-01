# Step 5 — A Fortaleza (Docker, Resiliência & Deploy)

## O que foi implementado

- **Dockerização Multi-stage:** Separação entre ambiente de compilação (Builder) e runtime (Final) para reduzir o tamanho da imagem e aumentar a segurança.
- **Resiliência de NIFs (Native Implemented Functions):** Garantia de compatibilidade da biblioteca `crypto` do Erlang com as versões de OpenSSL do Alpine Linux.
- **Configuração de Runtime Dinâmica:** Adaptação do `runtime.exs` para suportar diferentes portas, hosts e protocolos via variáveis de ambiente.
- **Persistência via Volumes:** Mapeamento de banco de dados SQLite para garantir que o estado dos nós não seja perdido ao reiniciar o container.
- **Ajuste de Segurança de Origem:** Configuração de `check_origin: false` para permitir acesso local via Docker sem bloqueios de WebSocket/LiveView.

---

## Arquitetura da Infraestrutura

```mermaid
graph TD
    subgraph "Host (Chromebook/Recrutador)"
        Browser[Navegador: localhost:4001]
        DB_File[(realtime_state_engine_prod.db)]
    end

    subgraph "Docker Container (w-core)"
        Bandit[Servidor Bandit: Porta 4000]
        Release[Elixir Release: Beam VM]
        Ecto[Ecto SQLite Adapter]
    end

    Browser <-->|Mapeamento 4001:4000| Bandit
    Bandit <--> Release
    Release <--> Ecto
    Ecto <-->|Volume Mount| DB_File
```

---

## Arquivos Criados/Modificados

### `Dockerfile` (Multi-stage)

Estrategicamente dividido para ser eficiente e leve.

**Estágio Builder (`elixir:1.18-alpine`):**

- Instala `build-base` e `git` para compilar dependências que usam C.
- Executa `mix release` para gerar um binário auto-executável que não depende do código-fonte ou do Mix no runtime.

**Estágio Final (`elixir:1.18-alpine`):**

- Usa a mesma base do builder para evitar erros de linkagem de bibliotecas (como o erro de `crypto` / `EVP_PKEY_sign_message_init`).
- Contém apenas o binário compilado e as bibliotecas mínimas do sistema (`openssl`, `libstdc++`).

---

### `config/runtime.exs` (Ajustado para Portabilidade)

O cérebro da configuração em tempo de execução.

- **Porta Dinâmica:** Lê `PORT` para o servidor interno (4000) e `EXTERNAL_PORT` para a URL gerada (4001), evitando erros de redirecionamento no LiveView.
- **Protocolo Adaptável:** Configurado para `http` em desenvolvimento/local, evitando que o Phoenix tente forçar `https` sem certificados.
- **Agnóstico de Origem:** `check_origin: false` permite que o recrutador acesse de qualquer IP/Host sem que o WebSocket recuse a conexão.

---

### `mix.exs` (Releases)

Configurado para gerar o binário dentro da pasta `_build/prod/rel/`.

- A release inclui o `cookie` de segurança da Erlang VM e todos os protocolos necessários para migrações automáticas.

---

## Decisões Arquiteturais

### Por que Elixir no Alpine?

O Alpine Linux reduz a superfície de ataque e o tamanho da imagem Docker. Usar a mesma imagem base (`elixir:1.18-alpine`) nos dois estágios do Docker garante que as Native Functions (NIFs) do Erlang encontrem as versões exatas de C que esperam.

### Migrações no Boot

O comando de inicialização do container executa `eval "RealtimeStateEngine.Release.migrate"` antes de subir o servidor. Isso garante que o banco SQLite esteja sempre na última versão sem intervenção manual do usuário/recrutador.

### Persistência via Bind Mount

Ao mapear a pasta do banco de dados, permitimos que o desenvolvedor inspecione o arquivo SQLite diretamente no host (usando extensões do VS Code ou DB Browser) enquanto o container roda.

---

## Comandos para o usuário

| Ação     | Comando                                                                                            |
| -------- | -------------------------------------------------------------------------------------------------- |
| Build    | `docker build -t w-core .`                                                                         |
| Execução | `docker run -it -p 4001:4000 -v $(pwd):/app/db -e SECRET_KEY_BASE="..." -e PHX_SERVER=true w-core` |
| Acesso   | `http://localhost:4001`                                                                            |

---

## Trade-offs de Infraestrutura

| Decisão             | Vantagem                                                |
| ------------------- | ------------------------------------------------------- |
| Check Origin: false | Facilidade extrema para rodar localmente.               |
| SQLite no Docker    | Zero dependência de serviços externos (Postgres/Redis). |
| Multi-stage Build   | Imagem final limpa e profissional.                      |
