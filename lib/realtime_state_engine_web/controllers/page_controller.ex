defmodule RealtimeStateEngineWeb.PageController do
  use RealtimeStateEngineWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
