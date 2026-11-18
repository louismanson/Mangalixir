defmodule MangalixirWeb.LibrarySettingsTest do
  use MangalixirWeb.ConnCase, async: true

  import Mangalixir.AccountsFixtures

  alias Mangalixir.AppSettings
  alias Mangalixir.Mangas

  defp document(conn, status \\ 200) do
    conn
    |> html_response(status)
    |> LazyHTML.from_document()
  end

  defp count(conn, selector) do
    conn
    |> document()
    |> LazyHTML.query(selector)
    |> Enum.count()
  end

  defp create_manga!(attrs) do
    {:ok, manga} = Mangas.create_manga(Map.merge(%{files: ["/uploads/page-1.jpg"]}, attrs))
    manga
  end

  describe "a public library" do
    test "opens every library page to visitors", %{conn: conn} do
      manga = create_manga!(%{title: "Open Manga"})

      for path <- [~p"/", ~p"/tags", ~p"/series", ~p"/original-series", ~p"/mangas/#{manga}"] do
        assert conn |> get(path) |> html_response(200)
      end
    end
  end

  describe "a library that needs an account" do
    setup do
      {:ok, _app_setting} = AppSettings.update_settings(%{public_library: false})
      %{manga: create_manga!(%{title: "Private Manga"})}
    end

    test "sends visitors to log in from every library page", %{conn: conn, manga: manga} do
      for path <- [~p"/", ~p"/tags", ~p"/series", ~p"/original-series", ~p"/mangas/#{manga}"] do
        conn = get(conn, path)

        assert redirected_to(conn) == ~p"/users/log-in"
        assert get_session(conn, :user_return_to) == path
      end
    end

    test "keeps the login and the adult alert open", %{conn: conn} do
      assert conn |> get(~p"/users/log-in") |> html_response(200)
      assert conn |> post(~p"/adult-alert") |> redirected_to()
    end

    test "lets logged in users browse", %{conn: conn, manga: manga} do
      conn = log_in_user(conn, user_fixture())

      assert count(get(conn, ~p"/"), "#manga-#{manga.id}") == 1
    end
  end

  describe "the continue reading section" do
    test "shows on the home page and the manga page by default", %{conn: conn} do
      manga = create_manga!(%{title: "Readable"})

      assert count(get(conn, ~p"/"), "#continue-reading") == 1
      assert count(get(conn, ~p"/mangas/#{manga}"), "[data-continue-button]") == 1
    end

    test "goes away when turned off", %{conn: conn} do
      manga = create_manga!(%{title: "Readable"})
      {:ok, _app_setting} = AppSettings.update_settings(%{show_continue_reading: false})

      assert count(get(conn, ~p"/"), "#continue-reading") == 0
      assert count(get(conn, ~p"/mangas/#{manga}"), "[data-continue-button]") == 0
    end
  end

  describe "the series" do
    setup do
      {:ok, original_series} = Mangas.create_original_series(%{name: "star_saga"})

      chapter =
        create_manga!(%{
          title: "Star Saga Chapter 1",
          original_series_id: original_series.id,
          chapter_number: Decimal.new("1")
        })

      %{chapter: chapter}
    end

    test "show by default", %{conn: conn, chapter: chapter} do
      home = get(conn, ~p"/")

      assert count(home, ".navbar a[href='/original-series']") == 1
      assert count(home, "#series-library-section") == 1
      assert count(home, "#manga-#{chapter.id}") == 0
      assert count(get(conn, ~p"/mangas/#{chapter}"), "#manga-series-banner") == 1
      assert conn |> get(~p"/original-series/star_saga") |> html_response(200)
    end

    test "go away when turned off", %{conn: conn, chapter: chapter} do
      {:ok, _app_setting} = AppSettings.update_settings(%{show_series: false})

      home = get(conn, ~p"/")
      assert count(home, ".navbar a[href='/original-series']") == 0
      assert count(home, "#series-library-section") == 0

      manga_page = get(conn, ~p"/mangas/#{chapter}")
      assert count(manga_page, "#manga-series-banner") == 0
      assert count(manga_page, "#manga-series-link") == 0

      assert conn |> get(~p"/original-series") |> response(404)
      assert conn |> get(~p"/original-series/star_saga") |> response(404)
    end

    test "leave their chapters in the library as plain mangas", %{conn: conn, chapter: chapter} do
      {:ok, _app_setting} = AppSettings.update_settings(%{show_series: false})

      assert count(get(conn, ~p"/"), "#manga-#{chapter.id}") == 1
    end

    test "turn the series name into a list of parodies instead of a redirect", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{show_series: false})
      create_manga!(%{title: "Star Fan Comic", series: ["star_saga"]})

      assert conn |> get(~p"/series/star_saga") |> html_response(200)
    end
  end

  describe "the mangas per page" do
    setup do
      {:ok, _app_setting} = AppSettings.update_settings(%{mangas_per_page: 2})

      mangas =
        for number <- 1..5 do
          create_manga!(%{title: "Paged #{number}", tags: ["paged"]})
        end

      %{mangas: mangas}
    end

    test "limit the library to a page of mangas", %{conn: conn} do
      home = get(conn, ~p"/")

      assert count(home, "#manga-list > *") == 2
      assert count(home, "#manga-count") == 1
      assert count(home, "#manga-pagination-next") == 1
      assert count(home, "#manga-pagination-prev") == 0
    end

    test "walk through the pages and clamp the ones past the end", %{conn: conn} do
      middle = get(conn, ~p"/?page=2")
      assert count(middle, "#manga-list > *") == 2
      assert count(middle, "#manga-pagination-prev") == 1
      assert count(middle, "#manga-pagination-next") == 1

      last = get(conn, ~p"/?page=99")
      assert count(last, "#manga-list > *") == 1
      assert count(last, "#manga-pagination-next") == 0
    end

    test "count every manga, not only the ones on the page", %{conn: conn} do
      assert conn
             |> get(~p"/")
             |> Map.fetch!(:assigns)
             |> Map.fetch!(:pagination)
             |> Map.fetch!(:total) ==
               5
    end

    test "keep the search in the page links", %{conn: conn} do
      search = get(conn, ~p"/?q=paged")

      assert [href] =
               search
               |> document()
               |> LazyHTML.query("#manga-pagination-next")
               |> LazyHTML.attribute("href")

      assert %URI{path: "/", query: query} = URI.parse(href)
      assert URI.decode_query(query) == %{"q" => "paged", "page" => "2"}
    end

    test "page the tag pages too", %{conn: conn} do
      tag_page = get(conn, ~p"/tags/paged")

      assert count(tag_page, "#manga-list > *") == 2
      assert count(tag_page, "#manga-pagination-next") == 1
    end

    test "page the admin dashboard and keep its totals", %{conn: conn} do
      admin_conn = log_in_user(conn, admin_user_fixture())

      first = get(admin_conn, ~p"/admin")
      assert count(first, "#admin-manga-list > [id^='admin-manga-']") == 2
      assert count(first, "#admin-manga-pagination-next") == 1
      assert count(first, "#admin-manga-pagination-prev") == 0

      stats =
        for id <- ~w(admin-manga-count admin-page-count admin-tag-count), into: %{} do
          {id,
           first |> document() |> LazyHTML.query_by_id(id) |> LazyHTML.text() |> String.trim()}
        end

      assert stats == %{
               "admin-manga-count" => "5",
               "admin-page-count" => "5",
               "admin-tag-count" => "1"
             }

      last = get(admin_conn, ~p"/admin?page=3")
      assert count(last, "#admin-manga-list > [id^='admin-manga-']") == 1
      assert count(last, "#admin-manga-pagination-prev") == 1
      assert count(last, "#admin-manga-pagination-next") == 0
    end

    test "hide the links when everything fits", %{conn: conn} do
      {:ok, _app_setting} = AppSettings.update_settings(%{mangas_per_page: 200})

      assert count(get(conn, ~p"/"), "#manga-pagination") == 0
    end
  end
end
