defmodule MangalixirWeb.AdultAlertTest do
  use MangalixirWeb.ConnCase, async: true

  alias Mangalixir.AppSettings
  alias MangalixirWeb.SettingsAssigns

  defp query(conn, selector) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
  end

  defp count(conn, selector), do: conn |> query(selector) |> Enum.count()

  defp accepted(conn), do: put_req_cookie(conn, SettingsAssigns.accepted_cookie(), "accepted")

  describe "with adult mode and the alert on" do
    setup do
      {:ok, _app_setting} =
        AppSettings.update_settings(%{
          adult_mode: true,
          show_adult_alert: true,
          adult_alert_fallback_url: "https://example.com/safe"
        })

      :ok
    end

    test "asks the visitor to confirm they are an adult", %{conn: conn} do
      conn = get(conn, ~p"/tags?sort=name")

      assert count(conn, "dialog#adult-alert[open]") == 1
      assert count(conn, "#adult-alert-form[action='/adult-alert'][method='post']") == 1

      assert count(conn, "#adult-alert-form input[name='return_to'][value='/tags?sort=name']") ==
               1

      assert count(conn, "#adult-alert-accept[type='submit']") == 1
    end

    test "sends those who decline to the fallback address", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert conn |> query("#adult-alert-decline") |> LazyHTML.attribute("href") == [
               "https://example.com/safe"
             ]
    end

    test "remembers the visitor accepted and goes back to the page", %{conn: conn} do
      conn = post(conn, ~p"/adult-alert", %{return_to: "/tags?sort=name"})

      assert redirected_to(conn) == "/tags?sort=name"
      assert %{value: "accepted", max_age: max_age} = conn.resp_cookies["mangalixir_adult_alert"]
      assert max_age > 0

      conn = conn |> recycle() |> get(~p"/")
      assert count(conn, "#adult-alert") == 0
    end

    test "only goes back to pages of this site", %{conn: conn} do
      for return_to <- ["https://evil.example", "//evil.example", "/\\evil.example", nil] do
        assert conn |> post(~p"/adult-alert", %{return_to: return_to}) |> redirected_to() == "/"
      end
    end

    test "doesn't ask again once accepted", %{conn: conn} do
      assert conn |> accepted() |> get(~p"/") |> count("#adult-alert") == 0
    end
  end

  test "doesn't ask while the alert is off", %{conn: conn} do
    {:ok, _app_setting} =
      AppSettings.update_settings(%{adult_mode: true, show_adult_alert: false})

    assert conn |> get(~p"/") |> count("#adult-alert") == 0
  end

  test "doesn't ask while adult mode is off", %{conn: conn} do
    {:ok, _app_setting} =
      AppSettings.update_settings(%{adult_mode: false, show_adult_alert: true})

    assert conn |> get(~p"/") |> count("#adult-alert") == 0
  end
end
