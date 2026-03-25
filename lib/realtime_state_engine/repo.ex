defmodule RealtimeStateEngine.Repo do
  use Ecto.Repo,
    otp_app: :realtime_state_engine,
    adapter: Ecto.Adapters.SQLite3
end
