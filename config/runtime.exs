import Config

if System.get_env("PHX_SERVER") do
  config :realtime_state_engine, RealtimeStateEngineWeb.Endpoint, server: true
end

# Porta padrão vinda do ambiente ou 4000
port = String.to_integer(System.get_env("PORT") || "4000")

config :realtime_state_engine, RealtimeStateEngineWeb.Endpoint, http: [port: port]

if config_env() == :prod do
  database_path =
    System.get_env("DATABASE_PATH") ||
      raise "environment variable DATABASE_PATH is missing."

  config :realtime_state_engine, RealtimeStateEngine.Repo,
    database: database_path,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "5")

  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise "environment variable SECRET_KEY_BASE is missing."

  host = System.get_env("PHX_HOST") || "example.com"

  config :realtime_state_engine, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :realtime_state_engine, RealtimeStateEngineWeb.Endpoint,
    # ALTERADO: Mudamos de https/443 para http/4001 (ou a porta que você usar no host)
    url: [
      host: host,
      port: String.to_integer(System.get_env("EXTERNAL_PORT") || "4001"),
      scheme: "http"
    ],
    http: [
      # Bind em todas as interfaces para o Docker conseguir rotear
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base,
    # ADICIONADO: Isso libera a conexão do WebSocket (LiveView) no seu navegador
    check_origin: false
end
