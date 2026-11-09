defmodule MangalixirWeb.ParodiesSettingTest do
  use MangalixirWeb.ConnCase, async: true

  alias Mangalixir.AppSettings
  alias Mangalixir.MangaFields
  alias Mangalixir.Mangas

  defp document(conn) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
  end

  defp count(conn, selector) do
    conn
    |> document()
    |> LazyHTML.query(selector)
    |> Enum.count()
  end

  setup do
    {:ok, original_series} = Mangas.create_original_series(%{name: "star_saga"})

    {:ok, chapter} =
      Mangas.create_manga(%{
        title: "Star Saga Chapter 1",
        files: ["/uploads/page-1.jpg"],
        original_series_id: original_series.id,
        chapter_number: Decimal.new("1")
      })

    {:ok, parody} =
      Mangas.create_manga(%{
        title: "Star Fan Comic",
        files: ["/uploads/page-1.jpg"],
        series: ["star_saga", "comet_saga"],
        tags: ["stargazing"],
        circle: "starlight_circle"
      })

    {:ok, standalone} =
      Mangas.create_manga(%{
        title: "Star Oneshot",
        files: ["/uploads/page-1.jpg"],
        tags: ["stargazing"],
        circle: "starlight_circle"
      })

    {:ok, _tag} = MangaFields.create_manga_field(%{kind: "tag", name: "stargazing"})

    %{chapter: chapter, parody: parody, standalone: standalone}
  end

  defp stargazing_count(conn) do
    conn
    |> get(~p"/tags")
    |> Map.fetch!(:assigns)
    |> Map.fetch!(:fields)
    |> Enum.find(&(&1.name == "stargazing"))
    |> Map.fetch!(:manga_count)
  end

  describe "with the parodies on" do
    test "shows them everywhere", %{conn: conn, parody: parody} do
      assert conn |> get(~p"/") |> count(".navbar a[href='/series']") == 1
      assert conn |> get(~p"/series") |> html_response(200)
      assert conn |> get(~p"/series/comet_saga") |> html_response(200)

      series_page = get(conn, ~p"/original-series/star_saga")
      assert count(series_page, "#series-view-parodies-link") == 1

      manga_page = get(conn, ~p"/mangas/#{parody.id}")
      assert count(manga_page, "#manga-parody-badge") == 1
      assert count(manga_page, "a[href='/series/comet_saga']") == 1

      assert conn |> get(~p"/") |> count("#manga-#{parody.id}") == 1
      assert conn |> get(~p"/tags/stargazing") |> count("#manga-#{parody.id}") == 1
      assert stargazing_count(conn) == 2
    end
  end

  describe "with the parodies off" do
    setup do
      {:ok, _app_setting} = AppSettings.update_settings(%{show_parodies: false})
      :ok
    end

    test "removes the series link from the navbar", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert conn.assigns.show_parodies == false
      assert count(conn, ".navbar a[href='/series']") == 0
      assert count(conn, ".navbar a[href='/original-series']") == 1
    end

    test "turns the series pages into not found", %{conn: conn} do
      assert conn |> get(~p"/series") |> response(404)
      assert conn |> get(~p"/series/comet_saga") |> response(404)
      assert conn |> get(~p"/series/star_saga") |> response(404)
    end

    test "shows only the original chapters of an original series", %{
      conn: conn,
      chapter: chapter,
      parody: parody
    } do
      series_page = get(conn, ~p"/original-series/star_saga")
      assert count(series_page, "#series-view-parodies-link") == 0
      assert count(series_page, "nav.segmented") == 0

      parodies_view = get(conn, ~p"/original-series/star_saga?view=parodies")
      assert count(parodies_view, "#manga-#{chapter.id}") == 1
      assert count(parodies_view, "#manga-#{parody.id}") == 0
    end

    test "hides the parody badge and series of a manga", %{conn: conn, parody: parody} do
      manga_page = get(conn, ~p"/mangas/#{parody.id}")

      assert count(manga_page, "#manga-parody-badge") == 0
      assert count(manga_page, "a[href^='/series/']") == 0
      assert count(manga_page, "[id^='original-series-link-']") == 0
    end

    test "leaves the parodies out of all mangas", %{
      conn: conn,
      parody: parody,
      standalone: standalone
    } do
      library = get(conn, ~p"/")
      assert count(library, "#manga-#{parody.id}") == 0
      assert count(library, "#manga-#{standalone.id}") == 1

      search = get(conn, ~p"/?q=star")
      assert count(search, "#manga-#{parody.id}") == 0
      assert count(search, "#manga-#{standalone.id}") == 1
    end

    test "leaves the parodies out of the tag, artist and circle pages", %{
      conn: conn,
      parody: parody,
      standalone: standalone
    } do
      tag_page = get(conn, ~p"/tags/stargazing")
      assert count(tag_page, "#manga-#{parody.id}") == 0
      assert count(tag_page, "#manga-#{standalone.id}") == 1

      circle_page = get(conn, ~p"/circles/starlight_circle")
      assert count(circle_page, "#manga-#{parody.id}") == 0
      assert count(circle_page, "#manga-#{standalone.id}") == 1

      assert stargazing_count(conn) == 1
    end
  end
end
