defmodule YspSimulatorWeb.PageControllerTest do
  use YspSimulatorWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")

    document =
      conn
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert document |> LazyHTML.query_by_id("simulator-home") |> Enum.count() == 1
    assert document |> LazyHTML.query_by_id("fixed-otp-behavior") |> LazyHTML.text() =~ "123456"
  end
end
