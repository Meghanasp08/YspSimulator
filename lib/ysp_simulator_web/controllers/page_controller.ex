defmodule YspSimulatorWeb.PageController do
  use YspSimulatorWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
