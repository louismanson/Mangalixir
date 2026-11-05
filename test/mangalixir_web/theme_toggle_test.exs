defmodule MangalixirWeb.ThemeToggleTest do
  use MangalixirWeb.ConnCase, async: true

  import Mangalixir.AccountsFixtures

  defp select(conn, selector) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
  end

  test "the footer offers the theme toggle to visitors", %{conn: conn} do
    conn = get(conn, ~p"/")

    assert conn |> select("#footer-theme-toggle[data-theme-toggle]") |> Enum.count() == 1
    assert conn |> select("#user-menu-theme-toggle") |> Enum.count() == 0
  end

  test "logged in users get the toggle in the account menu and the footer", %{conn: conn} do
    conn = conn |> log_in_user(user_fixture()) |> get(~p"/")

    assert conn |> select("#user-menu #user-menu-theme-toggle[data-theme-toggle]") |> Enum.count() ==
             1

    assert conn |> select("#footer-theme-toggle[data-theme-toggle]") |> Enum.count() == 1
  end

  test "both toggle states are rendered so CSS can pick one", %{conn: conn} do
    conn = get(conn, ~p"/")

    assert conn |> select("#footer-theme-toggle .hero-moon") |> Enum.count() == 1
    assert conn |> select("#footer-theme-toggle .hero-sun") |> Enum.count() == 1
  end

  test "the logo has a version for each theme", %{conn: conn} do
    conn = get(conn, ~p"/")

    sources = conn |> select("#site-footer img") |> LazyHTML.attribute("src")

    assert Enum.any?(sources, &String.contains?(&1, "/images/brand/logo-on-dark"))
    assert Enum.any?(sources, &String.contains?(&1, "/images/brand/logo."))
  end
end
