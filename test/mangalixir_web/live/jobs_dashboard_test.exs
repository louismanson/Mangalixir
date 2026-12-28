defmodule MangalixirWeb.JobsDashboardTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.AccountsFixtures
  import Phoenix.LiveViewTest

  defp jobs_links(conn, selector) do
    conn
    |> get(~p"/admin")
    |> html_response(200)
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
    |> Enum.count()
  end

  @tag :normal
  test "sends visitors who are not admins away from the jobs dashboard", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/admin/jobs")

    user_conn = log_in_user(build_conn(), user_fixture())
    assert {:error, {:redirect, %{to: "/"}}} = live(user_conn, ~p"/admin/jobs")
    assert {:error, {:redirect, %{to: "/"}}} = live(user_conn, ~p"/admin/jobs/dead")
  end

  @tag :normal
  test "the admin menus open the dashboard in a new tab", %{conn: conn} do
    conn = log_in_user(conn, admin_user_fixture())
    link = ~s(a[href="/admin/jobs"][target="_blank"][rel="noopener"])

    assert jobs_links(conn, ".sidebar " <> link) == 1
    assert jobs_links(conn, "#admin-menu-panel " <> link) == 1
  end

  @tag :lite
  test "the lite edition has no dashboard", %{conn: conn} do
    conn = log_in_user(conn, admin_user_fixture())

    assert jobs_links(conn, ~s(a[href="/admin/jobs"])) == 0
    assert conn |> get(~p"/admin/jobs") |> response(404)
    assert conn |> get(~p"/admin/jobs/dead") |> response(404)
  end
end
