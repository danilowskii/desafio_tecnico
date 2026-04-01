# Estágio 1: Builder
FROM elixir:1.18-alpine AS builder

# Instala ferramentas básicas para compilar dependências (como as que usam C)
RUN apk add --no-cache build-base git

WORKDIR /app

# Correção dos Typos: hex e rebar
RUN mix local.hex --force && mix local.rebar --force

# Configura ambiente de produção
ENV MIX_ENV=prod

# Cache de dependências
COPY mix.exs mix.lock ./
RUN mix deps.get --only prod
RUN mix deps.compile

# Copia o código necessário para o build
COPY config config
COPY lib lib
COPY priv priv
COPY assets assets 

# Compila e gera a release oficial do Elixir
RUN mix compile
RUN mix release

# -------------------------------------------------------------------------------
# Estágio 2: Imagem Final (Compatível)
# Mudamos de alpine puro para elixir:1.18-alpine para garantir que as libs de crypto batam
FROM elixir:1.18-alpine 

# Instalamos as libs de runtime necessárias
RUN apk add --no-cache libstdc++ openssl ncurses-libs libgcc

WORKDIR /app

# Cria a pasta onde o banco de dados vai ficar
RUN mkdir -p /app/db

ENV MIX_ENV=prod

# Copia a release gerada no estágio anterior
# Importante: o caminho da release no builder é baseado no nome do projeto em mix.exs
COPY --from=builder /app/_build/prod/rel/realtime_state_engine ./

# Garante que o script de inicialização seja executável
RUN chmod +x /app/bin/realtime_state_engine

# Comando de inicialização: roda as migrações e sobe o nó
CMD ["/bin/sh", "-c", "./bin/realtime_state_engine eval \"RealtimeStateEngine.Release.migrate\" && ./bin/realtime_state_engine start"]