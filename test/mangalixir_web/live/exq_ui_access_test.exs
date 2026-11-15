defmodule MangalixirWeb.ExqUIAccessTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.AccountsFixtures
  import Phoenix.LiveViewTest

  # Tests run without Redis, so only the redirects are checked: the dashboard
  # itself needs the Exq API server.
  test "sends visitors who are not admins away from the jobs dashboard", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/admin/jobs")

    user_conn = log_in_user(build_conn(), user_fixture())
    assert {:error, {:redirect, %{to: "/"}}} = live(user_conn, ~p"/admin/jobs")
    assert {:error, {:redirect, %{to: "/"}}} = live(user_conn, ~p"/admin/jobs/dead")
  end
end
