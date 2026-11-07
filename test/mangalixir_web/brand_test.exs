defmodule MangalixirWeb.BrandTest do
  use MangalixirWeb.ConnCase, async: true

  import Mangalixir.AccountsFixtures

  alias Mangalixir.AppSettings

  defp attributes(conn, selector, attribute) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute(attribute)
  end

  defp head_links(conn) do
    %{
      favicons: attributes(conn, "link[rel=icon]", "href"),
      apple_touch_icon: attributes(conn, "link[rel=apple-touch-icon]", "href"),
      manifest: attributes(conn, "link[rel=manifest]", "href")
    }
  end

  describe "standard artwork" do
    test "is used by default", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert conn.assigns.brand == :standard

      assert head_links(conn) == %{
               favicons: ["/favicon.ico", "/images/brand/favicon.svg"],
               apple_touch_icon: ["/images/brand/apple-touch-icon.png"],
               manifest: ["/site.webmanifest"]
             }

      assert attributes(conn, ".navbar img", "src") == [
               "/images/brand/logo.svg",
               "/images/brand/logo-on-dark.svg"
             ]
    end

    test "stays with adult mode alone", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})

      assert get(conn, ~p"/").assigns.brand == :standard
    end

    test "stays with the adult logo alone", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_logo: true})

      assert get(conn, ~p"/").assigns.brand == :standard
    end
  end

  describe "with adult mode and the adult logo" do
    setup do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true, adult_logo: true})
      :ok
    end

    test "uses the cheeky artwork in the head, navbar and footer", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert conn.assigns.brand == :cheeky

      assert head_links(conn) == %{
               favicons: [
                 "/images/brand/cheeky/favicon.ico",
                 "/images/brand/cheeky/favicon.svg"
               ],
               apple_touch_icon: ["/images/brand/cheeky/apple-touch-icon.png"],
               manifest: ["/images/brand/cheeky/site.webmanifest"]
             }

      cheeky_logos = ["/images/brand/cheeky/logo.svg", "/images/brand/cheeky/logo-on-dark.svg"]

      assert attributes(conn, ".navbar img", "src") == cheeky_logos
      assert attributes(conn, "#site-footer img", "src") == cheeky_logos
    end

    test "uses the cheeky logo on the account screens", %{conn: conn} do
      conn = get(conn, ~p"/users/log-in")

      assert attributes(conn, "main > div > a img", "src") == [
               "/images/brand/cheeky/logo.svg",
               "/images/brand/cheeky/logo-on-dark.svg"
             ]
    end

    test "uses the cheeky logo in the admin", %{conn: conn} do
      conn =
        conn
        |> log_in_user(admin_user_fixture())
        |> get(~p"/admin")

      assert attributes(conn, ".navbar a[href='/'] img", "src") == [
               "/images/brand/cheeky/logo.svg",
               "/images/brand/cheeky/logo-on-dark.svg"
             ]
    end
  end

  test "every cheeky file the app links to exists" do
    static = Application.app_dir(:mangalixir, "priv/static")

    for file <- ~w(favicon.ico favicon.svg apple-touch-icon.png site.webmanifest logo.svg
                   logo-on-dark.svg icon-192.png icon-512.png icon-maskable-512.png) do
      path = MangalixirWeb.BrandComponents.brand_asset(:cheeky, file)
      assert File.exists?(Path.join(static, path)), "missing #{path}"
    end
  end
end
