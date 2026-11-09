defmodule MangalixirWeb.BlacklistedTagsTest do
  use MangalixirWeb.ConnCase, async: true

  alias Mangalixir.AppSettings
  alias Mangalixir.MangaFields
  alias Mangalixir.Mangas

  import Mangalixir.AccountsFixtures

  defp count(conn, selector) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> Enum.count()
  end

  defp field_names(conn) do
    conn.assigns.fields
    |> Enum.map(& &1.name)
  end

  defp manga(attrs) do
    {:ok, manga} =
      attrs
      |> Enum.into(%{files: ["/uploads/page-1.jpg"], artists: ["night_ink"]})
      |> Mangas.create_manga()

    manga
  end

  setup do
    {:ok, original_series} = Mangas.create_original_series(%{name: "night_saga"})

    chapter_1 =
      manga(%{
        title: "Night Saga Chapter 1",
        original_series_id: original_series.id,
        chapter_number: Decimal.new("1")
      })

    gore_chapter =
      manga(%{
        title: "Night Saga Chapter 2",
        tags: ["gore"],
        original_series_id: original_series.id,
        chapter_number: Decimal.new("2")
      })

    chapter_3 =
      manga(%{
        title: "Night Saga Chapter 3",
        original_series_id: original_series.id,
        chapter_number: Decimal.new("3")
      })

    clean = manga(%{title: "Night Oneshot", tags: ["action"]})
    gore = manga(%{title: "Night Horror", tags: ["action", "gore"], series: ["night_saga"]})

    {:ok, _tag} = MangaFields.create_manga_field(%{kind: "tag", name: "action"})
    {:ok, _tag} = MangaFields.create_manga_field(%{kind: "tag", name: "gore"})
    {:ok, _settings} = AppSettings.update_settings(%{blacklisted_tags: ["gore"]})

    %{
      chapter_1: chapter_1,
      gore_chapter: gore_chapter,
      chapter_3: chapter_3,
      clean: clean,
      gore: gore
    }
  end

  test "leaves blacklisted mangas out of the library and the searches", %{
    conn: conn,
    clean: clean,
    gore: gore
  } do
    library = get(conn, ~p"/")
    assert count(library, "#manga-#{clean.id}") == 1
    assert count(library, "#manga-#{gore.id}") == 0

    search = get(conn, ~p"/?q=night")
    assert count(search, "#manga-#{clean.id}") == 1
    assert count(search, "#manga-#{gore.id}") == 0

    assert conn |> get(~p"/?q=gore") |> count("article[id^='manga-']") == 0
  end

  test "leaves the blacklisted tags out of the search suggestions", %{conn: conn} do
    suggestions =
      conn |> get(~p"/") |> Map.fetch!(:assigns) |> Map.fetch!(:manga_field_suggestions)

    assert Enum.any?(suggestions, &(&1.value == "action"))
    refute Enum.any?(suggestions, &(&1.value == "gore"))
  end

  test "leaves blacklisted mangas out of the field pages", %{
    conn: conn,
    clean: clean,
    gore: gore
  } do
    tag_page = get(conn, ~p"/tags/action")
    assert count(tag_page, "#manga-#{clean.id}") == 1
    assert count(tag_page, "#manga-#{gore.id}") == 0

    artist_page = get(conn, ~p"/artists/night_ink")
    assert count(artist_page, "#manga-#{gore.id}") == 0

    assert conn |> get(~p"/tags/gore") |> count("#manga-#{gore.id}") == 0
    assert conn |> get(~p"/series/night_saga") |> redirected_to() =~ "/original-series/night_saga"
  end

  test "lists the tags without the blacklisted ones nor their mangas", %{conn: conn} do
    tags = get(conn, ~p"/tags")

    assert field_names(tags) == ["action"]
    assert [%{manga_count: 1}] = tags.assigns.fields
  end

  test "leaves blacklisted mangas out of the original series", %{
    conn: conn,
    chapter_1: chapter_1,
    gore_chapter: gore_chapter,
    gore: gore
  } do
    chapters = get(conn, ~p"/original-series/night_saga")
    assert count(chapters, "#manga-#{chapter_1.id}") == 1
    assert count(chapters, "#manga-#{gore_chapter.id}") == 0

    parodies = get(conn, ~p"/original-series/night_saga?view=parodies")
    assert count(parodies, "#manga-#{gore.id}") == 0

    assert [%{name: "night_saga", manga_count: 2}] =
             get(conn, ~p"/original-series").assigns.fields
  end

  test "answers a blacklisted manga as not found", %{conn: conn, gore: gore} do
    assert_error_sent 404, fn -> get(conn, ~p"/mangas/#{gore.id}") end
    assert_error_sent 404, fn -> get(conn, ~p"/mangas/#{gore.id}/pages/1") end
  end

  test "skips blacklisted chapters between chapters", %{
    conn: conn,
    chapter_1: chapter_1,
    chapter_3: chapter_3
  } do
    chapter_page = get(conn, ~p"/mangas/#{chapter_1.id}")

    assert chapter_page.assigns.next_chapter.id == chapter_3.id
    assert count(chapter_page, "#next-chapter-link[href='/mangas/#{chapter_3.id}']") == 1
  end

  test "keeps blacklisted mangas in the admin", %{gore: gore} do
    conn = log_in_user(build_conn(), admin_user_fixture())

    assert conn |> get(~p"/admin") |> count("#admin-manga-list [href*='/mangas/#{gore.id}']") > 0
    assert conn |> get(~p"/admin/mangas/#{gore.id}/edit") |> html_response(200)
  end

  test "shows everything again once the blacklist is empty", %{conn: conn, gore: gore} do
    {:ok, _settings} = AppSettings.update_settings(%{blacklisted_tags: []})

    assert conn |> get(~p"/") |> count("#manga-#{gore.id}") == 1
    assert conn |> get(~p"/mangas/#{gore.id}") |> html_response(200)
  end
end
