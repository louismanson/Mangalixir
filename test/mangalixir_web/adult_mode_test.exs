defmodule MangalixirWeb.AdultModeTest do
  use MangalixirWeb.ConnCase, async: true

  import Mangalixir.AccountsFixtures

  alias Mangalixir.AppSettings
  alias Mangalixir.Mangas

  defp attributes(conn, selector, attribute) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute(attribute)
  end

  defp texts(conn, selector) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.split() |> Enum.join(" ")))
  end

  defp parody_fixture do
    {:ok, _series} = Mangas.create_original_series(%{name: "moon_saga"})

    {:ok, manga} =
      Mangas.create_manga(%{
        title: "Moon Fan Comic",
        files: ["/uploads/page-1.jpg"],
        series: ["moon_saga"]
      })

    manga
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

  describe "wording" do
    test "keeps the usual names without adult mode", %{conn: conn} do
      manga = parody_fixture()

      conn = get(conn, ~p"/original-series/moon_saga")
      assert texts(conn, ".navbar a[href='/original-series']") == ["Original series"]
      assert texts(conn, ".navbar a[href='/series']") == ["Series"]
      assert texts(conn, "#series-view-parodies-link") == ["Parodies 1"]

      assert build_conn() |> get(~p"/mangas/#{manga.id}") |> texts("#manga-parody-badge") == [
               "Parody"
             ]
    end

    test "calls series doujinshi and original series series with adult mode", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})
      manga = parody_fixture()

      conn = get(conn, ~p"/original-series/moon_saga")
      assert conn.assigns.adult_mode
      assert texts(conn, ".navbar a[href='/original-series']") == ["Series"]
      assert texts(conn, ".navbar a[href='/series']") == ["Doujinshi"]
      assert texts(conn, "#series-view-parodies-link") == ["Doujinshi 1"]

      assert build_conn() |> get(~p"/mangas/#{manga.id}") |> texts("#manga-parody-badge") == [
               "Doujinshi"
             ]
    end

    test "uses doujinshi in the empty parodies view with adult mode", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})
      {:ok, _series} = Mangas.create_original_series(%{name: "lonely_saga"})

      conn = get(conn, ~p"/original-series/lonely_saga?view=parodies")

      assert [title] = texts(conn, "#empty-series-parodies h2, #empty-series-parodies h3")
      assert title == "No doujinshi for this series yet"
    end

    test "uses doujinshi in the admin original series page with adult mode", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})
      parody_fixture()

      conn =
        conn
        |> log_in_user(admin_user_fixture())
        |> get(~p"/admin/original-series")

      assert [counts] = texts(conn, "#admin-original-series-list li p.tnum")
      assert counts =~ "1 doujinshi"
    end
  end

  describe "page titles" do
    test "keep the usual names without adult mode", %{conn: conn} do
      parody_fixture()

      assert conn |> get(~p"/series") |> texts("h1") == ["Series"]
      assert conn |> get(~p"/original-series") |> texts("h1") == ["Original series"]

      assert conn |> get(~p"/series/moon_fan") |> texts("#manga-home header p:first-child") == [
               "Series"
             ]
    end

    test "rename the series pages with adult mode", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})
      parody_fixture()

      series = get(conn, ~p"/series")
      assert texts(series, "h1") == ["Doujinshi"]
      assert texts(series, "#series-count") == ["1 doujinshi"]

      original_series = get(conn, ~p"/original-series")
      assert texts(original_series, "h1") == ["Series"]
      assert texts(original_series, "#original-series-count") == ["1 series"]

      assert conn |> get(~p"/series/moon_fan") |> texts("#manga-home header p:first-child") == [
               "Doujinshi"
             ]
    end

    test "rename the admin original series page with adult mode", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})

      conn =
        conn
        |> log_in_user(admin_user_fixture())
        |> get(~p"/admin/original-series")

      assert texts(conn, "h1") == ["Series"]
      assert texts(conn, ".sidebar a[href='/admin/original-series']") == ["Series"]
    end

    test "use the Spanish plural doujinshis", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})
      manga = parody_fixture()

      conn = get(conn, ~p"/series?locale=es")
      assert texts(conn, "h1") == ["Doujinshis"]
      assert texts(conn, ".navbar a[href='/series']") == ["Doujinshis"]

      assert conn |> get(~p"/mangas/#{manga.id}") |> texts("#manga-parody-badge") == [
               "Doujinshi"
             ]
    end
  end
end
