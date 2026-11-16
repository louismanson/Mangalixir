defmodule MangalixirWeb.PageControllerTest do
  use MangalixirWeb.ConnCase

  alias Mangalixir.MangaFields
  alias Mangalixir.Mangas

  import Mangalixir.AccountsFixtures

  setup do
    library_dir =
      System.tmp_dir!()
      |> Path.join("mangalixir-test-library-#{System.unique_integer([:positive])}")

    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    {:ok, admin_conn: log_in_user(Phoenix.ConnTest.build_conn(), admin_user_fixture())}
  end

  test "GET / renders the public manga list empty state", %{conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-search-panel") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-search-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-search-input") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-manga-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-link") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("empty-admin-link") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("auth-nav") |> Enum.count() == 0
  end

  test "GET / shows admin links only for admins", %{admin_conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("admin-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-admin-link") |> Enum.count() == 1
  end

  test "GET / renders the site footer", %{conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("site-footer") |> Enum.count() == 1
  end

  test "GET / renders mangas from the database", %{conn: conn} do
    manga = manga_fixture()

    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-#{manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-link-#{manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-manga-list") |> Enum.count() == 0
  end

  test "GET / searches mangas by query", %{conn: conn} do
    matching_manga =
      manga_fixture(%{
        title: "Rain Letter",
        artists: ["Mina Cloud"],
        tags: ["romance"]
      })

    other_manga = manga_fixture(%{title: "Stone Road", artists: ["Nora Lane"], tags: ["action"]})

    conn = get(conn, ~p"/?q=mina")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-search-panel") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-search-clear") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{matching_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("empty-manga-list") |> Enum.count() == 0
  end

  test "GET / exposes manga field suggestions for search autocomplete", %{conn: conn} do
    manga_field_fixture(%{kind: "tag", name: "female:big_glasses"})
    manga_field_fixture(%{kind: "artist", name: "Mina Cloud"})

    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html
           |> LazyHTML.query("#manga-search-panel[data-manga-search-autocomplete]")
           |> Enum.count() == 1

    assert html
           |> LazyHTML.query("#manga-search-input[data-manga-search-input]")
           |> Enum.count() == 1

    assert html
           |> LazyHTML.query("#manga-search-options[data-manga-search-options]")
           |> Enum.count() == 1

    suggestions =
      html
      |> LazyHTML.query_by_id("manga-search-panel")
      |> LazyHTML.attribute("data-manga-search-suggestions")
      |> List.first()
      |> Jason.decode!()

    assert %{"value" => "female:big_glasses", "label" => "Female: Big Glasses", "kind" => "Tag"} in suggestions
    assert %{"value" => "mina_cloud", "label" => "Mina Cloud", "kind" => "Artist"} in suggestions
  end

  test "GET / combines multiple manga field terms", %{conn: conn} do
    matching_manga =
      manga_fixture(%{
        title: "Shared Glasses",
        tags: ["female:glasses", "male:glasses"]
      })

    missing_tag_manga =
      manga_fixture(%{
        title: "Single Glasses",
        tags: ["female:glasses"]
      })

    conn = get(conn, ~p"/?q=female:glasses male:glasses")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-#{matching_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{missing_tag_manga.id}") |> Enum.count() == 0
  end

  test "GET / renders a search empty state", %{conn: conn} do
    manga = manga_fixture(%{title: "Rain Letter"})

    conn = get(conn, ~p"/?q=missing")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-search-panel") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{manga.id}") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("empty-manga-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-search-clear-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-admin-link") |> Enum.count() == 0
  end

  test "GET /tags renders the created tags empty state", %{conn: conn} do
    conn = get(conn, ~p"/tags")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("tags-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-tags-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-tags-admin-link") |> Enum.count() == 0
  end

  test "GET /tags shows the empty state create link only for admins", %{admin_conn: conn} do
    conn = get(conn, ~p"/tags")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("empty-tags-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-tags-admin-link") |> Enum.count() == 1
  end

  test "GET /tags renders created tags with manga usage counts", %{conn: conn} do
    manga_field_fixture(%{kind: "tag", name: "action"})
    manga_field_fixture(%{kind: "tag", name: "drama"})
    manga_fixture(%{tags: ["action"]})
    manga_fixture(%{title: "Soft Rain", tags: ["action"]})

    conn = get(conn, ~p"/tags")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("tags-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("tags-count") |> text_content() == "2 tags"
    assert html |> LazyHTML.query_by_id("tags-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("tag-action") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("tag-drama") |> Enum.count() == 1
    assert html |> LazyHTML.query("#tag-action[href='/tags/action']") |> Enum.count() == 1
    assert html |> LazyHTML.query("#tag-drama[href='/tags/drama']") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-tags-list") |> Enum.count() == 0
  end

  test "GET /tags renders compound tag links safely", %{conn: conn} do
    manga_field_fixture(%{kind: "tag", name: "female:big_glasses"})

    conn = get(conn, ~p"/tags")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html
           |> LazyHTML.query("#tag-female-big_glasses[href='/tags/female%3Abig_glasses']")
           |> Enum.count() == 1
  end

  test "GET /tags/:tag_name renders mangas filtered by tag", %{conn: conn} do
    tagged_manga = manga_fixture(%{title: "Tagged Story", tags: ["action"]})
    other_manga = manga_fixture(%{title: "Other Story", tags: ["drama"]})

    conn = get(conn, ~p"/tags/action")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{tagged_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
  end

  test "GET /tags/:tag_name renders mangas filtered by compound tag", %{conn: conn} do
    tagged_manga = manga_fixture(%{title: "Tagged Story", tags: ["female:big_glasses"]})
    other_manga = manga_fixture(%{title: "Other Story", tags: ["drama"]})

    conn = get(conn, "/tags/female%3Abig_glasses")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{tagged_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
  end

  test "GET /tags formats tag labels for display", %{conn: conn} do
    manga_field_fixture(%{kind: "tag", name: "female:big_glasses"})

    conn = get(conn, ~p"/tags")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("tag-female-big_glasses") |> text_content() =~
             "Big Glasses"

    assert html |> LazyHTML.query_by_id("tag-female-big_glasses-gender-icon") |> text_content() =~
             "♀"

    refute html |> LazyHTML.query_by_id("tag-female-big_glasses") |> text_content() =~ "female:"
    refute html |> LazyHTML.query_by_id("tag-female-big_glasses") |> text_content() =~ "_"
  end

  test "GET /artists renders created artists with manga usage counts", %{conn: conn} do
    manga_field_fixture(%{kind: "artist", name: "akira_lane"})
    manga_field_fixture(%{kind: "artist", name: "mina_fox"})
    manga_fixture(%{artists: ["akira_lane"]})
    manga_fixture(%{title: "Second Dawn", artists: ["akira_lane"]})

    conn = get(conn, ~p"/artists")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("artists-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("artists-count") |> text_content() == "2 artists"
    assert html |> LazyHTML.query_by_id("artists-list") |> Enum.count() == 1

    assert html
           |> LazyHTML.query("#artist-akira_lane[href='/artists/akira_lane']")
           |> Enum.count() == 1

    assert html |> LazyHTML.query("#artist-akira_lane") |> text_content() =~ "Used in 2 mangas"

    assert html |> LazyHTML.query("#artist-mina_fox[href='/artists/mina_fox']") |> Enum.count() ==
             1
  end

  test "GET /artists/:artist_name renders mangas filtered by artist", %{conn: conn} do
    artist_manga = manga_fixture(%{title: "Artist Story", artists: ["akira_lane"]})
    other_manga = manga_fixture(%{title: "Other Story", artists: ["mina_fox"]})

    conn = get(conn, ~p"/artists/akira_lane")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{artist_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
  end

  test "GET /original-series renders created original series with manga usage counts", %{
    conn: conn
  } do
    {:ok, series} =
      Mangas.create_original_series(%{name: "Moon Saga", cover: "/uploads/series/moon.jpg"})

    manga_fixture(%{original_series_id: series.id})
    manga_fixture(%{title: "Moon Saga 2", original_series_id: series.id})

    conn = get(conn, ~p"/original-series")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("original-series-page") |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("original-series-count") |> text_content() ==
             "1 original series"

    assert html
           |> LazyHTML.query("#original-series-moon_saga[href='/original-series/moon_saga']")
           |> Enum.count() ==
             1

    assert html |> LazyHTML.query("#original-series-moon_saga") |> text_content() =~
             "Used in 2 mangas"

    assert html
           |> LazyHTML.query("#original-series-moon_saga img[src='/uploads/series/moon.jpg']")
           |> Enum.count() == 1
  end

  test "GET /original-series does not use manga covers as series covers", %{conn: conn} do
    {:ok, series} = Mangas.create_original_series(%{name: "Moon Saga"})
    manga_fixture(%{original_series_id: series.id, files: ["/uploads/manga-cover.jpg"]})

    conn = get(conn, ~p"/original-series")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("original-series-moon_saga") |> Enum.count() == 1
    assert html |> LazyHTML.query("#original-series-moon_saga img") |> Enum.count() == 0
  end

  test "GET /original-series/:original_series_name defaults to original chapters and allows toggling to parodies",
       %{conn: conn} do
    {:ok, series} = Mangas.create_original_series(%{name: "Moon Saga"})

    series_chapter =
      manga_fixture(%{
        title: "Series Story",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

    parody_manga =
      manga_fixture(%{title: "Moon Parody", series: ["moon_saga"], original_series_id: nil})

    other_manga = manga_fixture(%{title: "Other Story"})

    # Default view shows the official chapters
    conn = get(conn, ~p"/original-series/moon_saga")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{series_chapter.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{parody_manga.id}") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0

    # ?view=parodies shows every manga that parodies the series
    conn_parodies = get(conn, ~p"/original-series/moon_saga?view=parodies")
    html_parodies = html_response(conn_parodies, 200) |> LazyHTML.from_fragment()

    assert html_parodies |> LazyHTML.query_by_id("manga-#{parody_manga.id}") |> Enum.count() == 1

    assert html_parodies |> LazyHTML.query_by_id("manga-#{series_chapter.id}") |> Enum.count() ==
             0
  end

  test "GET /mangas/:id shows the manga series link", %{conn: conn} do
    {:ok, series} = Mangas.create_original_series(%{name: "Moon Saga"})
    manga = manga_fixture(%{original_series_id: series.id})

    conn = get(conn, ~p"/mangas/#{manga}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html
           |> LazyHTML.query("#manga-series-link[href='/original-series/moon_saga']")
           |> Enum.count() ==
             1
  end

  test "GET /circles/:circle_name renders mangas filtered by circle", %{conn: conn} do
    circle_manga = manga_fixture(%{title: "Circle Story", circle: "moon_press"})
    other_manga = manga_fixture(%{title: "Other Story", circle: "sun_room"})

    conn = get(conn, ~p"/circles/moon_press")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-#{circle_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
  end

  test "GET /original-series/:original_series_name ignores mangas from other series", %{
    conn: conn
  } do
    {:ok, series} = Mangas.create_original_series(%{name: "Original Work"})
    {:ok, other_series} = Mangas.create_original_series(%{name: "Moon Drift"})

    series_manga =
      manga_fixture(%{
        title: "Series Story",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

    other_manga =
      manga_fixture(%{
        title: "Other Story",
        original_series_id: other_series.id,
        chapter_number: Decimal.new("1")
      })

    conn = get(conn, ~p"/original-series/original_work")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-#{series_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
  end

  test "GET /series/:series_name redirects to the original series parodies when it exists",
       %{conn: conn} do
    {:ok, _series} = Mangas.create_original_series(%{name: "Original Work"})

    conn = get(conn, ~p"/series/original_work")

    assert redirected_to(conn) == ~p"/original-series/original_work?view=parodies"
  end

  test "GET /series lists parodied series names with usage counts", %{conn: conn} do
    manga_fixture(%{title: "Parody 1", series: ["kanojo okarishimasu"]})
    manga_fixture(%{title: "Parody 2", series: ["kanojo okarishimasu", "naruto"]})

    conn = get(conn, ~p"/series")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query("#series-kanojo_okarishimasu") |> text_content() =~
             "Used in 2 mangas"

    assert html |> LazyHTML.query("#series-naruto") |> text_content() =~ "Used in 1 manga"
  end

  test "GET /series/:series_name renders mangas that parody the series", %{conn: conn} do
    parody_manga = manga_fixture(%{title: "Parody Story", series: ["original_work"]})
    other_manga = manga_fixture(%{title: "Other Story", series: ["moon_drift"]})

    conn = get(conn, ~p"/series/original_work")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{parody_manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{other_manga.id}") |> Enum.count() == 0
  end

  test "GET /mangas/:id formats tag labels for display", %{conn: conn} do
    manga = manga_fixture(%{tags: ["female:big_glasses"]})

    conn = get(conn, ~p"/mangas/#{manga}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query("#manga-tags span") |> text_content() =~ "Big Glasses"
    assert html |> LazyHTML.query("#manga-tags span") |> text_content() =~ "♀"
    refute html |> LazyHTML.query("#manga-tags span") |> text_content() =~ "female:"
    refute html |> LazyHTML.query("#manga-tags span") |> text_content() =~ "_"
  end

  test "GET /mangas/:id renders manga details and pages", %{conn: conn} do
    manga =
      manga_fixture(%{
        title: "dawn runner",
        alternative_title: "sunrise runner",
        artists: ["akira lane"],
        circle: "moon press",
        tags: ["action adventure"],
        type: "manga",
        language: "english",
        series: ["original work"],
        characters: ["mika chan"],
        files: ["/uploads/page-1.jpg", "/uploads/page-2.jpg"],
        finished: true
      })

    conn = get(conn, ~p"/mangas/#{manga}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-show") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-title") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-title") |> text_content() == "Dawn Runner"

    assert html |> LazyHTML.query_by_id("manga-alternative-title") |> text_content() ==
             "Sunrise Runner"

    assert html |> LazyHTML.query_by_id("manga-finished-status") |> text_content() == "Finished"
    assert html |> LazyHTML.query_by_id("manga-type") |> text_content() == "Manga"
    assert html |> LazyHTML.query("#manga-language > span") |> text_content() == "🇺🇸"

    assert html |> LazyHTML.query_by_id("manga-language") |> text_content() |> String.split() ==
             ["🇺🇸", "English"]

    assert html |> LazyHTML.query_by_id("manga-info") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-tags") |> Enum.count() == 1
    assert html |> LazyHTML.query("#manga-info #manga-tags") |> Enum.count() == 1
    assert html |> LazyHTML.query("#manga-tags span") |> text_content() == "Action Adventure"

    assert html
           |> LazyHTML.query("#manga-tags a[href='/tags/action%20adventure']")
           |> Enum.count() == 1

    assert html
           |> LazyHTML.query("#manga-info a[href='/series/original_work']")
           |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("manga-cover-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-page-1") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-page-2") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-page-link-1") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-page-link-2") |> Enum.count() == 1
  end

  test "GET /mangas/:id paginates the manga gallery in groups of 40 pages", %{conn: conn} do
    manga =
      manga_fixture(%{
        files: Enum.map(1..41, &"/uploads/page-#{&1}.jpg")
      })

    first_page = get(conn, ~p"/mangas/#{manga}")
    first_page_html = html_response(first_page, 200) |> LazyHTML.from_fragment()

    assert first_page_html |> LazyHTML.query("#manga-pages figure") |> Enum.count() == 40
    assert first_page_html |> LazyHTML.query_by_id("manga-page-1") |> Enum.count() == 1
    assert first_page_html |> LazyHTML.query_by_id("manga-page-40") |> Enum.count() == 1
    assert first_page_html |> LazyHTML.query_by_id("manga-page-41") |> Enum.count() == 0
    assert first_page_html |> LazyHTML.query_by_id("manga-page-pagination") |> Enum.count() == 1
    assert first_page_html |> LazyHTML.query_by_id("manga-page-next") |> Enum.count() == 1

    assert first_page_html |> LazyHTML.query_by_id("manga-page-prev-disabled") |> Enum.count() ==
             1

    second_page = get(conn, ~p"/mangas/#{manga}?page=2")
    second_page_html = html_response(second_page, 200) |> LazyHTML.from_fragment()

    assert second_page_html |> LazyHTML.query("#manga-pages figure") |> Enum.count() == 1
    assert second_page_html |> LazyHTML.query_by_id("manga-page-1") |> Enum.count() == 0
    assert second_page_html |> LazyHTML.query_by_id("manga-page-41") |> Enum.count() == 1
    assert second_page_html |> LazyHTML.query_by_id("manga-page-prev") |> Enum.count() == 1

    assert second_page_html |> LazyHTML.query_by_id("manga-page-next-disabled") |> Enum.count() ==
             1
  end

  test "GET /mangas/:id renders an empty page state when the manga has no files", %{conn: conn} do
    manga = manga_fixture(%{files: []})

    conn = get(conn, ~p"/mangas/#{manga}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-show") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-no-pages") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-pages") |> Enum.count() == 0
  end

  test "GET /mangas/:id/pages/:page renders the reader with next and previous links", %{
    conn: conn
  } do
    manga =
      manga_fixture(%{
        files: ["/uploads/page-1.jpg", "/uploads/page-2.jpg", "/uploads/page-3.jpg"]
      })

    conn = get(conn, ~p"/mangas/#{manga}/pages/2")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-reader") |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("reader-page-image-2") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("reader-previous-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("reader-next-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("reader-back-link") |> Enum.count() == 1
  end

  test "GET /mangas/:id/pages/:page disables previous and next at the edges", %{conn: conn} do
    manga = manga_fixture(%{files: ["/uploads/page-1.jpg", "/uploads/page-2.jpg"]})

    first_page = get(conn, ~p"/mangas/#{manga}/pages/1")
    first_page_html = html_response(first_page, 200) |> LazyHTML.from_fragment()

    assert first_page_html |> LazyHTML.query_by_id("reader-previous-disabled") |> Enum.count() ==
             1

    assert first_page_html |> LazyHTML.query_by_id("reader-next-link") |> Enum.count() == 1

    last_page = get(conn, ~p"/mangas/#{manga}/pages/2")
    last_page_html = html_response(last_page, 200) |> LazyHTML.from_fragment()

    assert last_page_html |> LazyHTML.query_by_id("reader-previous-link") |> Enum.count() == 1
    assert last_page_html |> LazyHTML.query_by_id("reader-next-disabled") |> Enum.count() == 1
  end

  test "GET /mangas/:id/pages/:page redirects when the page is not available", %{conn: conn} do
    manga = manga_fixture(%{files: ["/uploads/page-1.jpg"]})

    conn = get(conn, ~p"/mangas/#{manga}/pages/9")

    assert redirected_to(conn) == ~p"/mangas/#{manga}"
  end

  test "GET /admin redirects anonymous users to log in", %{conn: conn} do
    conn = get(conn, ~p"/admin")

    assert redirected_to(conn) == ~p"/users/log-in"
  end

  test "GET /admin redirects non-admin users home", %{conn: conn} do
    conn =
      conn
      |> log_in_user(user_fixture())
      |> get(~p"/admin")

    assert redirected_to(conn) == ~p"/"
  end

  test "GET /admin moves the account options to the navbar menu", %{admin_conn: conn} do
    conn = get(conn, ~p"/admin")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()
    [csp] = get_resp_header(conn, "content-security-policy")

    assert html
           |> LazyHTML.query(
             ~s(.navbar #user-menu summary img[src^="https://www.gravatar.com/avatar/"])
           )
           |> Enum.count() == 1

    assert html |> LazyHTML.query("#user-menu-email") |> LazyHTML.text() ==
             conn.assigns.current_scope.user.email

    assert html |> LazyHTML.query_by_id("user-menu-settings-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("user-menu-log-out-link") |> Enum.count() == 1
    assert html |> LazyHTML.query(~s(.sidebar a[href="/users/settings"])) |> Enum.count() == 0
    assert html |> LazyHTML.query(~s(a[href="/users/log-out"])) |> Enum.count() == 1
    assert csp =~ ~r/img-src [^;]*https:\/\/www\.gravatar\.com/
  end

  test "GET / shows the account menu only to signed-in users", %{conn: conn} do
    anonymous = conn |> get(~p"/") |> html_response(200) |> LazyHTML.from_fragment()
    assert anonymous |> LazyHTML.query_by_id("user-menu") |> Enum.count() == 0

    signed_in =
      Phoenix.ConnTest.build_conn()
      |> log_in_user(user_fixture())
      |> get(~p"/")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert signed_in |> LazyHTML.query_by_id("user-menu") |> Enum.count() == 1
  end

  test "GET /users/settings links to admin only for admins", %{admin_conn: admin_conn} do
    admin_html =
      admin_conn |> get(~p"/users/settings") |> html_response(200) |> LazyHTML.from_fragment()

    user_html =
      Phoenix.ConnTest.build_conn()
      |> log_in_user(user_fixture())
      |> get(~p"/users/settings")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert admin_html |> LazyHTML.query(~s(a[href="/admin"])) |> Enum.count() == 1
    assert user_html |> LazyHTML.query(~s(a[href="/admin"])) |> Enum.count() == 0
  end

  test "GET /users/settings shows the avatar and logs out only from the account menu" do
    html =
      Phoenix.ConnTest.build_conn()
      |> log_in_user(user_fixture())
      |> get(~p"/users/settings")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert html
           |> LazyHTML.query(~s(#settings-page img[src^="https://www.gravatar.com/avatar/"]))
           |> Enum.count() == 1

    assert html |> LazyHTML.query("#user-menu-settings-link") |> LazyHTML.text() =~
             "Account settings"

    assert html |> LazyHTML.query(~s(a[href="/users/log-out"])) |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("user-menu-log-out-link") |> Enum.count() == 1
  end

  test "GET /admin renders the admin home", %{admin_conn: conn} do
    conn = get(conn, ~p"/admin")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("admin-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("new-manga-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-link") |> Enum.count() == 0

    assert html |> LazyHTML.query(".navbar a[href='/admin']:not(.drawer-item)") |> Enum.count() ==
             0

    assert html |> LazyHTML.query("#admin-menu-panel a[href='/admin']") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-bulk-import-link") |> Enum.count() == 1

    assert html |> LazyHTML.query(~s(.sidebar a[href="/admin/mangas/import"])) |> Enum.count() ==
             1

    assert html |> LazyHTML.query(~s(.sidebar a[href="/admin/manga-fields"])) |> Enum.count() == 1

    assert html
           |> LazyHTML.query(~s(.sidebar a[href="/admin/jobs"][target="_blank"][rel="noopener"]))
           |> Enum.count() == 1

    assert html
           |> LazyHTML.query(~s(#admin-menu-panel a[href="/admin/jobs"][target="_blank"]))
           |> Enum.count() == 1

    assert html |> LazyHTML.query("a[href='/admin/manga-fields'][target]") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("admin-empty-manga-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-manga-list") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("manga-form") |> Enum.count() == 0
  end

  test "GET /admin/mangas/new renders the manga form", %{admin_conn: conn} do
    manga_field_fixture(%{kind: "artist", name: "Mina Fox"})

    conn = get(conn, ~p"/admin/mangas/new")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("new-manga-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-page-files") |> Enum.count() == 1
    assert html |> LazyHTML.query("#manga-page-files[webkitdirectory]") |> Enum.count() == 1
    assert html |> LazyHTML.query("#manga-page-files[multiple]") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-submit-status") |> Enum.count() == 1

    assert html |> LazyHTML.query("#manga-form[data-submitting-form]") |> Enum.count() == 1

    assert html |> LazyHTML.query("#submit-manga[data-submitting-form-submit]") |> Enum.count() ==
             1

    assert html |> LazyHTML.query_by_id("manage-manga-fields-link") |> Enum.count() == 1
  end

  test "GET /admin/mangas/new exposes each original series' artists to the form",
       %{admin_conn: conn} do
    {:ok, series} =
      Mangas.create_original_series(%{name: "Death Note", author: "Tsugumi Ohba, Takeshi Obata"})

    conn = get(conn, ~p"/admin/mangas/new")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    [artists_json] =
      html
      |> LazyHTML.query("#manga-original-series")
      |> LazyHTML.attribute("data-original-series-artists")

    assert Jason.decode!(artists_json) == %{
             to_string(series.id) => [
               %{"value" => "tsugumi_ohba", "label" => "Tsugumi Ohba"},
               %{"value" => "takeshi_obata", "label" => "Takeshi Obata"}
             ]
           }
  end

  test "GET /admin/mangas/import renders the bulk manga import form", %{admin_conn: conn} do
    conn = get(conn, ~p"/admin/mangas/import")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("import-mangas-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("bulk-manga-import-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("bulk-manga-page-files") |> Enum.count() == 1
    assert html |> LazyHTML.query("#bulk-manga-page-files[webkitdirectory]") |> Enum.count() == 1
    assert html |> LazyHTML.query("#bulk-manga-page-files[multiple]") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("bulk-manga-import-status") |> Enum.count() == 1

    assert html |> LazyHTML.query("[data-bulk-manga-import-form]") |> Enum.count() == 1
    assert html |> LazyHTML.query("[data-bulk-manga-import-submit]") |> Enum.count() == 1

    assert html |> LazyHTML.query("#bulk-manga-import-form[data-submitting-form]") |> Enum.count() ==
             1
  end

  test "GET /admin/manga-fields renders catalog management", %{admin_conn: conn} do
    field = manga_field_fixture(%{kind: "language", name: "spanish_language"})

    conn = get(conn, ~p"/admin/manga-fields?kind=language")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-fields-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-search-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-gender") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("manga-field-list-language") |> Enum.count() == 1

    assert html
           |> LazyHTML.query(
             "#manga-field-form input[name='manga_field[kind]'][value='language']"
           )
           |> Enum.count() == 1

    assert html
           |> LazyHTML.query("#manga-field-kind-tab-language[aria-current='page']")
           |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("manga-field-#{field.id}") |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("manga-field-#{field.id}") |> text_content() =~
             "Spanish Language"

    refute html |> LazyHTML.query_by_id("manga-field-#{field.id}") |> text_content() =~ "_"

    assert html |> LazyHTML.query_by_id("delete-manga-field-form-#{field.id}") |> Enum.count() ==
             1

    assert html |> LazyHTML.query_by_id("delete-manga-field-#{field.id}") |> Enum.count() == 1
  end

  test "GET /admin/manga-fields shows gender icons for gendered tags", %{admin_conn: conn} do
    field = manga_field_fixture(%{kind: "tag", name: "male:big_glasses"})

    conn = get(conn, ~p"/admin/manga-fields?kind=tag")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-field-#{field.id}") |> text_content() =~
             "Big Glasses"

    assert html |> LazyHTML.query_by_id("manga-field-gender-icon-#{field.id}") |> text_content() =~
             "♂"

    refute html |> LazyHTML.query_by_id("manga-field-#{field.id}") |> text_content() =~ "male:"
    refute html |> LazyHTML.query_by_id("manga-field-#{field.id}") |> text_content() =~ "_"
  end

  test "GET /admin/manga-fields shows only the selected list", %{admin_conn: conn} do
    tag = manga_field_fixture(%{kind: "tag", name: "adventure"})
    artist = manga_field_fixture(%{kind: "artist", name: "some_artist"})

    conn = get(conn, ~p"/admin/manga-fields?kind=tag")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-field-#{tag.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-#{artist.id}") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("manga-field-gender") |> Enum.count() == 1
  end

  test "GET /admin/manga-fields falls back to the first list for unknown kinds", %{
    admin_conn: conn
  } do
    conn = get(conn, ~p"/admin/manga-fields?kind=nope")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-field-list-artist") |> Enum.count() == 1
  end

  test "GET /admin/manga-fields searches within the list", %{admin_conn: conn} do
    match = manga_field_fixture(%{kind: "tag", name: "female:big_glasses"})
    other = manga_field_fixture(%{kind: "tag", name: "adventure"})

    conn = get(conn, ~p"/admin/manga-fields?#{[kind: "tag", q: "Big Glasses"]}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-field-#{match.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-#{other.id}") |> Enum.count() == 0
  end

  test "GET /admin/manga-fields paginates long lists", %{admin_conn: conn} do
    for number <- 1..61 do
      manga_field_fixture(%{
        kind: "artist",
        name: "artist_#{String.pad_leading("#{number}", 3, "0")}"
      })
    end

    first_page = conn |> get(~p"/admin/manga-fields?kind=artist") |> html_response(200)
    first_html = LazyHTML.from_fragment(first_page)

    assert first_html |> LazyHTML.query("#manga-field-items > li") |> Enum.count() == 60
    assert first_html |> LazyHTML.query_by_id("manga-field-next-page") |> Enum.count() == 1
    assert first_html |> LazyHTML.query_by_id("manga-field-prev-page") |> Enum.count() == 0

    second_page =
      conn |> get(~p"/admin/manga-fields?kind=artist&page=2") |> html_response(200)

    second_html = LazyHTML.from_fragment(second_page)

    assert second_html |> LazyHTML.query("#manga-field-items > li") |> Enum.count() == 1
    assert second_html |> LazyHTML.query_by_id("manga-field-prev-page") |> Enum.count() == 1
    assert second_html |> LazyHTML.query_by_id("manga-field-next-page") |> Enum.count() == 0
  end

  test "POST /admin/manga-fields creates a selectable field", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/manga-fields", %{
        "manga_field" => %{"kind" => "character", "name" => "Chizuru Ichinose"}
      })

    assert redirected_to(conn) == ~p"/admin/manga-fields?kind=character"
    assert [field] = MangaFields.list_manga_fields("character")
    assert field.name == "chizuru_ichinose"
  end

  test "POST /admin/manga-fields prefixes tags with the selected gender", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/manga-fields", %{
        "manga_field" => %{"kind" => "tag", "gender" => "female", "name" => "Big Glasses"}
      })

    assert redirected_to(conn) == ~p"/admin/manga-fields?kind=tag"
    assert [field] = MangaFields.list_manga_fields("tag")
    assert field.name == "female:big_glasses"
  end

  test "POST /admin/manga-fields creates general tags without gender prefix", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/manga-fields", %{
        "manga_field" => %{"kind" => "tag", "gender" => "", "name" => "adventure"}
      })

    assert redirected_to(conn) == ~p"/admin/manga-fields?kind=tag"
    assert [field] = MangaFields.list_manga_fields("tag")
    assert field.name == "adventure"
  end

  test "DELETE /admin/manga-fields/:id deletes a selectable field", %{admin_conn: conn} do
    field = manga_field_fixture(%{kind: "tag", name: "adventure"})

    conn = delete(conn, ~p"/admin/manga-fields/#{field}", %{"q" => "adv", "page" => "2"})

    assert redirected_to(conn) == ~p"/admin/manga-fields?kind=tag&page=2&q=adv"
    assert MangaFields.list_manga_fields("tag") == []
  end

  test "GET /admin renders loaded mangas", %{admin_conn: conn} do
    manga = manga_fixture()
    {:ok, _series} = Mangas.create_original_series(%{name: "Moon Saga"})

    conn = get(conn, ~p"/admin")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("admin-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-manga-count") |> text_content() == "1"
    assert html |> LazyHTML.query_by_id("admin-page-count") |> text_content() == "1"
    assert html |> LazyHTML.query_by_id("admin-tag-count") |> text_content() == "1"
    assert html |> LazyHTML.query_by_id("admin-series-count") |> text_content() == "1"
    assert html |> LazyHTML.query_by_id("admin-empty-manga-list") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("admin-manga-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-manga-#{manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-manga-link-#{manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-edit-manga-#{manga.id}") |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("admin-delete-manga-form-#{manga.id}") |> Enum.count() ==
             1

    assert html |> LazyHTML.query_by_id("admin-delete-manga-#{manga.id}") |> Enum.count() == 1

    assert [confirmation] =
             html
             |> LazyHTML.query_by_id("admin-delete-manga-#{manga.id}")
             |> LazyHTML.attribute("data-confirm")

    assert confirmation == MangalixirWeb.PageHTML.delete_manga_confirmation(manga)
    assert confirmation =~ MangalixirWeb.PageHTML.chapter_label(manga)
  end

  test "GET /admin/mangas/:id/edit renders the manga edit form", %{admin_conn: conn} do
    manga = manga_fixture()

    conn = get(conn, ~p"/admin/mangas/#{manga}/edit")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("new-manga-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-title") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-alternative-title") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-original-series") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-series") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-finished") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("submit-manga") |> Enum.count() == 1
  end

  test "PUT /admin/mangas/:id updates a manga without replacing existing pages", %{
    admin_conn: conn
  } do
    manga = manga_fixture(%{files: ["/uploads/original-page-1.jpg"]})

    conn =
      put(conn, ~p"/admin/mangas/#{manga}", %{
        "manga" => %{
          "title" => "Updated Dawn",
          "alternative_title" => "Updated Sunrise",
          "artists" => ["Nora Ink"],
          "description" => "Updated.",
          "circle" => "Moon Press",
          "tags" => ["drama"],
          "type" => "doujinshi",
          "language" => "spanish",
          "series" => ["Original"],
          "characters" => ["Mika"],
          "finished" => "true"
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    updated_manga = Mangas.get_manga!(manga.id)
    assert updated_manga.title == "Updated Dawn"
    assert updated_manga.alternative_title == "Updated Sunrise"
    assert updated_manga.artists == ["Nora Ink"]
    assert updated_manga.files == ["/uploads/original-page-1.jpg"]
    assert updated_manga.finished == true
  end

  test "PUT /admin/mangas/:id stores replacement pages under the manga id", %{
    admin_conn: conn
  } do
    manga = manga_fixture(%{files: ["/uploads/original-page-1.jpg"]})

    conn =
      put(conn, ~p"/admin/mangas/#{manga}", %{
        "manga" => %{
          "title" => "Updated Dawn",
          "artists" => ["Nora Ink"],
          "page_files" => [
            page_upload_fixture("02.png"),
            page_upload_fixture("01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    updated_manga = Mangas.get_manga!(manga.id)

    assert updated_manga.files == [
             "/uploads/mangas/#{manga.id}/0001.png",
             "/uploads/mangas/#{manga.id}/0002.png"
           ]
  end

  test "DELETE /admin/mangas/:id deletes a manga", %{admin_conn: conn} do
    manga = manga_fixture()

    conn = delete(conn, ~p"/admin/mangas/#{manga}")

    assert redirected_to(conn) == ~p"/admin"
    assert Mangas.list_mangas() == []
  end

  test "POST /admin/mangas creates a manga from the admin form", %{admin_conn: conn} do
    page_uploads = [
      page_upload_fixture("02.png"),
      page_upload_fixture("01.png")
    ]

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "Neon Tide",
          "alternative_title" => "Electric Tide",
          "artists" => ["Mina Fox", "Sol River"],
          "description" => "A compact test manga.",
          "circle" => "Wave Room",
          "tags" => ["cyberpunk", "adventure"],
          "type" => "manga",
          "language" => "spanish",
          "page_files" => page_uploads,
          "series" => ["Original"],
          "characters" => ["Lua", "Kai"],
          "finished" => "true"
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "Neon Tide"
    assert manga.alternative_title == "Electric Tide"
    assert manga.artists == ["Mina Fox", "Sol River"]
    assert manga.tags == ["cyberpunk", "adventure"]
    assert length(manga.files) == 2
    assert Enum.at(manga.files, 0) == "/uploads/mangas/#{manga.id}/0001.png"
    assert Enum.at(manga.files, 1) == "/uploads/mangas/#{manga.id}/0002.png"
    assert manga.characters == ["Lua", "Kai"]
    assert manga.finished == true
  end

  test "GET /uploads serves the imported pages from the library folder", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{"title" => "Neon Tide", "page_files" => [page_upload_fixture("01.png")]}
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [%{files: [page_path]} = manga] = Mangas.list_mangas()

    assert File.exists?(Path.join([Mangalixir.Library.path("mangas"), "#{manga.id}", "0001.png"]))
    assert build_conn() |> get(page_path) |> response(200) == "image"
  end

  test "POST /admin/mangas infers title and artist field from structured folder names", %{
    admin_conn: conn
  } do
    page_uploads = [
      page_upload_fixture("folder-02.png", "[Mina Fox] Neon Tide (123)[eng]/02.png"),
      page_upload_fixture("folder-01.png", "[Mina Fox] Neon Tide (123)[eng]/01.png")
    ]

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "artists" => [],
          "description" => "Imported from a folder.",
          "page_files" => page_uploads
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [artist_field] = MangaFields.list_manga_fields("artist")
    assert artist_field.name == "mina_fox"

    assert [manga] = Mangas.list_mangas()
    assert manga.id == 123
    assert manga.title == "Neon Tide"
    assert manga.artists == ["mina_fox"]
    assert length(manga.files) == 2
    assert Enum.at(manga.files, 0) == "/uploads/mangas/123/0001.png"
    assert Enum.at(manga.files, 1) == "/uploads/mangas/123/0002.png"
  end

  test "POST /admin/mangas infers folder metadata when language is omitted", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "artists" => [],
          "page_files" => [
            page_upload_fixture("folder-01.png", "[Sol River] Moon Drift (456)/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.id == 456
    assert manga.title == "Moon Drift"
    assert manga.artists == ["sol_river"]
    assert manga.files == ["/uploads/mangas/456/0001.png"]
  end

  test "POST /admin/mangas stores pages under autogenerated id when imported id exists", %{
    admin_conn: conn
  } do
    existing_manga = manga_fixture(%{id: 321, title: "Existing Gallery"})

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "artists" => [],
          "page_files" => [
            page_upload_fixture("folder-01.png", "[Sol River] Moon Drift (321)/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    manga =
      Mangas.list_mangas()
      |> Enum.find(&(&1.title == "Moon Drift"))

    assert manga.id != existing_manga.id
    assert manga.artists == ["sol_river"]
    assert manga.files == ["/uploads/mangas/#{manga.id}/0001.png"]
  end

  test "POST /admin/mangas infers chapter number and title from chapter folders", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Bleach"})

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "original_series_id" => Integer.to_string(series.id),
          "chapter_number" => "",
          "page_files" => [
            page_upload_fixture("ch01.png", "01/001.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.original_series_id == series.id
    assert Decimal.equal?(manga.chapter_number, Decimal.new(1))
    assert manga.title == "Bleach 1"
    assert length(manga.files) == 1
  end

  test "POST /admin/mangas titles a chapter folder without a series after the folder", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "original_series_id" => "",
          "chapter_number" => "",
          "page_files" => [page_upload_fixture("ch01.png", "Watch Ch. 7 /001.png")]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.chapter_number == nil
    assert manga.title == "Watch Ch. 7"
  end

  test "POST /admin/mangas names a chapter without title after its series and number", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "one_piece", display_title: "One Piece"})

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "  ",
          "original_series_id" => Integer.to_string(series.id),
          "chapter_number" => "12.0"
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "One Piece 12"
  end

  test "POST /admin/mangas keeps the title the user typed for a chapter", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Bleach"})

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "The Death and the Strawberry",
          "original_series_id" => Integer.to_string(series.id),
          "chapter_number" => "1"
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "The Death and the Strawberry"
  end

  test "POST /admin/mangas infers artist and title from folders without ids", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "artists" => [],
          "page_files" => [
            page_upload_fixture("sample.png", "[Kubo Tite] Zombie Powder/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "Zombie Powder"
    assert manga.artists == ["kubo_tite"]
  end

  test "POST /admin/mangas infers title from plain folder names without metadata", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "page_files" => [
            page_upload_fixture("page.png", "Berserk Pilot/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "Berserk Pilot"
  end

  test "POST /admin/mangas infers metadata from folder info text files", %{
    admin_conn: conn
  } do
    info_text = """
    Gallery ID: 1234

    Title: Nanatsu

    Alternative Title: Seven

    Artists: Kuro

    Groups: N/A

    Types: manga

    Series: original work

    Characters: N/A

    Tags: female:yuri, male:glasses, male:masked face, digital

    Language: English

    Finished: yes
    """

    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "alternative_title" => "",
          "artists" => [],
          "tags" => [],
          "characters" => [],
          "series" => [],
          "page_files" => [
            page_upload_fixture("01.png", "[Folder Artist] Folder Title (999)/01.png"),
            text_upload_fixture(
              "info.txt",
              "[Folder Artist] Folder Title (999)/info.txt",
              info_text
            )
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    assert [artist_field] = MangaFields.list_manga_fields("artist")
    assert artist_field.name == "kuro"
    assert [type_field] = MangaFields.list_manga_fields("type")
    assert type_field.name == "manga"
    assert [language_field] = MangaFields.list_manga_fields("language")
    assert language_field.name == "english"

    assert MangaFields.list_manga_fields("circle") == []
    assert MangaFields.list_manga_fields("character") == []

    assert MangaFields.list_manga_fields("tag") |> Enum.map(& &1.name) == [
             "digital",
             "female:yuri",
             "male:glasses",
             "male:masked_face"
           ]

    assert [manga] = Mangas.list_mangas()
    assert manga.id == 1234
    assert manga.title == "Nanatsu"
    assert manga.alternative_title == "Seven"
    assert manga.artists == ["kuro"]
    assert manga.series == ["original_work"]
    assert manga.original_series_id == nil
    assert Mangas.list_original_series() == []
    assert manga.circle == nil
    assert manga.type == "manga"
    assert manga.language == "english"
    assert manga.series == ["original_work"]
    assert manga.characters == []
    assert manga.finished == true

    assert manga.tags == [
             "female:yuri",
             "male:glasses",
             "male:masked_face",
             "digital"
           ]

    assert length(manga.files) == 1
    assert Enum.at(manga.files, 0) == "/uploads/mangas/1234/0001.png"
  end

  test "POST /admin/mangas/import creates mangas from child folders", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/mangas/import", %{
        "manga_import" => %{
          "page_files" => [
            page_upload_fixture("bulk-02.png", "Library/[Mina Fox] Neon Tide (123)/02.png"),
            page_upload_fixture("bulk-01.png", "Library/[Mina Fox] Neon Tide (123)/01.png"),
            page_upload_fixture("bulk-03.png", "Library/[Sol River] Moon Drift (456)/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    mangas = Mangas.list_mangas() |> Enum.sort_by(& &1.title)

    assert Enum.map(mangas, & &1.title) == ["Moon Drift", "Neon Tide"]

    neon_tide = Enum.find(mangas, &(&1.title == "Neon Tide"))
    moon_drift = Enum.find(mangas, &(&1.title == "Moon Drift"))

    assert neon_tide.id == 123
    assert neon_tide.artists == ["mina_fox"]
    assert neon_tide.files == ["/uploads/mangas/123/0001.png", "/uploads/mangas/123/0002.png"]

    assert moon_drift.id == 456
    assert moon_drift.artists == ["sol_river"]
    assert moon_drift.files == ["/uploads/mangas/456/0001.png"]
  end

  test "POST /admin/mangas/import with a series imports official numbered chapters", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Naruto"})

    conn =
      post(conn, ~p"/admin/mangas/import", %{
        "manga_import" => %{
          "original_series_id" => to_string(series.id),
          "page_files" => [
            page_upload_fixture("ch5-01.png", "Naruto/Capítulo 5/01.png"),
            page_upload_fixture("ch4-01.png", "Naruto/Capítulo 4/01.png"),
            text_upload_fixture("info.txt", "Naruto/Capítulo 4/info.txt", "Series: naruto\n")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    assert [chapter4, chapter5] = Mangas.list_chapters_for_original_series(series)
    assert Decimal.equal?(chapter4.chapter_number, 4)
    assert Decimal.equal?(chapter5.chapter_number, 5)
    assert chapter4.title == "Naruto 4"
    assert chapter5.title == "Naruto 5"
    assert chapter4.series == []
    assert Mangas.list_parodies_for_original_series(series) == []
  end

  test "POST /admin/mangas/import without a series does not number chapters", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas/import", %{
        "manga_import" => %{
          "original_series_id" => "",
          "page_files" => [page_upload_fixture("ch5-01.png", "Library/Chapter 5/01.png")]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.original_series_id == nil
    assert manga.chapter_number == nil
    assert manga.title == "Chapter 5"
  end

  test "GET /admin/original-series lists series with chapter and parody counts", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Naruto"})

    manga_fixture(%{
      title: "Chapter 1",
      original_series_id: series.id,
      chapter_number: Decimal.new("1")
    })

    manga_fixture(%{title: "Naruto Doujin", series: ["naruto"]})

    conn = get(conn, ~p"/admin/original-series")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("original-series-form") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("new-original-series-link") |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("admin-original-series-#{series.id}") |> text_content() =~
             "1 chapter"

    assert html |> LazyHTML.query_by_id("admin-original-series-#{series.id}") |> text_content() =~
             "1 parody"
  end

  test "GET /admin/original-series/new renders the form on its own page", %{
    admin_conn: conn
  } do
    html =
      conn
      |> get(~p"/admin/original-series/new")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("new-original-series-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("original-series-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-original-series-list") |> Enum.count() == 0
  end

  test "GET /admin/original-series/new redirects non-admin users home", %{conn: conn} do
    conn =
      conn
      |> log_in_user(user_fixture())
      |> get(~p"/admin/original-series/new")

    assert redirected_to(conn) == ~p"/"
  end

  test "POST /admin/original-series creates a base series", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/original-series", %{
        "original_series" => %{"name" => "Kanojo Okarishimasu", "author" => "Reiji Miyajima"}
      })

    assert redirected_to(conn) == ~p"/admin/original-series"

    assert %{name: "kanojo_okarishimasu", display_title: "Kanojo Okarishimasu"} =
             Mangas.get_original_series_by_name("kanojo okarishimasu")
  end

  test "POST /admin/original-series saves alternative names", %{admin_conn: conn} do
    manga_fixture(%{title: "Kanojo Doujin", series: ["kanojo_okarishimasu"]})

    new_html =
      conn
      |> get(~p"/admin/original-series/new")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert new_html
           |> LazyHTML.query(
             "#original-series-alternative-names option[value='kanojo_okarishimasu']"
           )
           |> Enum.count() == 1

    conn =
      post(conn, ~p"/admin/original-series", %{
        "original_series" => %{
          "name" => "Rent-a-Girlfriend",
          "alternative_names" => ["", "kanojo_okarishimasu"]
        }
      })

    assert redirected_to(conn) == ~p"/admin/original-series"
    series = Mangas.get_original_series_by_name("rent-a-girlfriend")
    assert series.alternative_names == ["kanojo_okarishimasu"]

    parodies_html =
      conn
      |> recycle()
      |> get(~p"/original-series/rent-a-girlfriend?view=parodies")
      |> html_response(200)

    assert parodies_html =~ "Kanojo Doujin"
  end

  test "POST /admin/original-series stores an uploaded cover image", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/original-series", %{
        "original_series" => %{
          "name" => "Moon Saga",
          "cover_file" => page_upload_fixture("cover.PNG")
        }
      })

    assert redirected_to(conn) == ~p"/admin/original-series"

    %{cover: "/uploads/series/" <> stored_name} = Mangas.get_original_series_by_name("moon saga")

    assert String.ends_with?(stored_name, ".png")

    assert "series"
           |> Mangalixir.Library.path()
           |> Path.join(stored_name)
           |> File.read!() == "image"

    assert conn |> recycle() |> get("/uploads/series/#{stored_name}") |> response(200) ==
             "image"
  end

  test "POST /admin/original-series rejects non image covers", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/original-series", %{
        "original_series" => %{
          "name" => "Moon Saga",
          "cover_file" => text_upload_fixture("cover.html", "cover.html", "<script></script>")
        }
      })

    html = html_response(conn, 422) |> LazyHTML.from_fragment()
    assert html |> LazyHTML.query_by_id("original-series-cover-file") |> Enum.count() == 1
    assert Mangas.get_original_series_by_name("moon saga") == nil
  end

  test "PUT /admin/original-series/:id keeps the cover when no image is uploaded", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Naruto", cover: "/uploads/series/naruto.jpg"})

    edit_html =
      conn
      |> get(~p"/admin/original-series/#{series.id}/edit")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert edit_html
           |> LazyHTML.query("#original-series-current-cover[src='/uploads/series/naruto.jpg']")
           |> Enum.count() == 1

    conn =
      put(conn, ~p"/admin/original-series/#{series.id}", %{
        "original_series" => %{"author" => "Masashi Kishimoto"}
      })

    assert redirected_to(conn) == ~p"/admin/original-series"
    assert %{cover: "/uploads/series/naruto.jpg"} = Mangas.get_original_series!(series.id)
  end

  test "POST /admin/original-series re-renders the form on errors", %{admin_conn: conn} do
    conn = post(conn, ~p"/admin/original-series", %{"original_series" => %{"name" => ""}})

    html = html_response(conn, 422) |> LazyHTML.from_fragment()
    assert html |> LazyHTML.query_by_id("new-original-series-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("original-series-form") |> Enum.count() == 1
  end

  test "PUT /admin/original-series/:id updates a series", %{admin_conn: conn} do
    series = series_fixture(%{name: "Naruto"})

    edit_html = conn |> get(~p"/admin/original-series/#{series.id}/edit") |> html_response(200)

    assert edit_html
           |> LazyHTML.from_fragment()
           |> LazyHTML.query_by_id("original-series-form")
           |> Enum.count() == 1

    conn =
      put(conn, ~p"/admin/original-series/#{series.id}", %{
        "original_series" => %{"author" => "Masashi Kishimoto", "status" => "finished"}
      })

    assert redirected_to(conn) == ~p"/admin/original-series"

    assert %{author: "Masashi Kishimoto", status: "finished"} =
             Mangas.get_original_series!(series.id)
  end

  test "PUT /admin/original-series/:id sets the language of the series and its chapters", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Naruto"})

    {:ok, chapter} =
      Mangas.create_manga(%{
        title: "Naruto 1",
        original_series_id: series.id,
        chapter_number: 1,
        language: "english"
      })

    edit_html = conn |> get(~p"/admin/original-series/#{series.id}/edit") |> html_response(200)

    assert edit_html
           |> LazyHTML.from_fragment()
           |> LazyHTML.query_by_id("original-series-language")
           |> Enum.count() == 1

    conn =
      put(conn, ~p"/admin/original-series/#{series.id}", %{
        "original_series" => %{"language" => "español"}
      })

    assert redirected_to(conn) == ~p"/admin/original-series"
    assert %{language: "español"} = Mangas.get_original_series!(series.id)
    assert %{language: "español"} = Mangas.get_manga!(chapter.id)
  end

  test "DELETE /admin/original-series/:id deletes a series and keeps its chapters", %{
    admin_conn: conn
  } do
    series = series_fixture(%{name: "Naruto"})
    chapter = manga_fixture(%{title: "Naruto 1", original_series_id: series.id})

    edit_html =
      conn
      |> get(~p"/admin/original-series/#{series.id}/edit")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert edit_html |> LazyHTML.query_by_id("delete-original-series") |> Enum.count() == 1

    list_html =
      conn
      |> get(~p"/admin/original-series")
      |> html_response(200)
      |> LazyHTML.from_fragment()

    assert list_html
           |> LazyHTML.query_by_id("delete-original-series-#{series.id}")
           |> Enum.count() == 1

    conn = delete(conn, ~p"/admin/original-series/#{series.id}")

    assert redirected_to(conn) == ~p"/admin/original-series"
    assert Mangas.get_original_series(series.id) == nil
    assert %{original_series_id: nil} = Mangas.get_manga!(chapter.id)
  end

  test "DELETE /admin/original-series/:id is only for admins", %{conn: conn} do
    series = series_fixture(%{name: "Naruto"})

    conn =
      conn
      |> log_in_user(user_fixture())
      |> delete(~p"/admin/original-series/#{series.id}")

    assert redirected_to(conn) == ~p"/"
    assert Mangas.get_original_series(series.id)
  end

  test "GET /admin/original-series redirects non-admin users home", %{conn: conn} do
    conn =
      conn
      |> log_in_user(user_fixture())
      |> get(~p"/admin/original-series")

    assert redirected_to(conn) == ~p"/"
  end

  test "POST /admin/mangas/import uses folder names when metadata is missing", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas/import", %{
        "manga_import" => %{
          "page_files" => [
            page_upload_fixture("valid-01.png", "Library/[Mina Fox] Neon Tide (123)/01.png"),
            page_upload_fixture("invalid-01.png", "Library/Loose Images/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"

    mangas = Mangas.list_mangas() |> Enum.sort_by(& &1.title)

    assert Enum.map(mangas, & &1.title) == ["Loose Images", "Neon Tide"]

    loose_images = Enum.find(mangas, &(&1.title == "Loose Images"))
    neon_tide = Enum.find(mangas, &(&1.title == "Neon Tide"))

    assert loose_images.files == ["/uploads/mangas/#{loose_images.id}/0001.png"]
    assert neon_tide.files == ["/uploads/mangas/123/0001.png"]
  end

  test "POST /admin/mangas/import ignores files in the parent folder root", %{
    admin_conn: conn
  } do
    conn =
      post(conn, ~p"/admin/mangas/import", %{
        "manga_import" => %{
          "page_files" => [
            page_upload_fixture("parent-cover.png", "Library/cover.png"),
            page_upload_fixture("valid-01.png", "Library/[Mina Fox] Neon Tide (123)/01.png")
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "Neon Tide"
    assert manga.files == ["/uploads/mangas/123/0001.png"]
  end

  test "POST /admin/mangas renders errors when the manga is invalid", %{admin_conn: conn} do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "",
          "artists" => "Mina Fox",
          "files" => "/uploads/neon-1.jpg"
        }
      })

    html = html_response(conn, 422) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("new-manga-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-form") |> Enum.count() == 1
    assert Mangas.list_mangas() == []
  end

  test "GET / renders series cards and excludes series chapters from standalone list", %{
    conn: conn
  } do
    {:ok, series} =
      Mangas.create_original_series(%{
        name: "Bocchi the Rock",
        display_title: "Bocchi the Rock!",
        author: "Aki Hamazi"
      })

    chapter1 =
      manga_fixture(%{
        title: "Chapter 1",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

    chapter2 =
      manga_fixture(%{
        title: "Chapter 2",
        original_series_id: series.id,
        chapter_number: Decimal.new("2")
      })

    standalone = manga_fixture(%{title: "Standalone Story", original_series_id: nil})

    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    # The series appears as a card
    assert html |> LazyHTML.query_by_id("series-card-#{series.id}") |> Enum.count() == 1

    assert html |> LazyHTML.query("#series-card-#{series.id}") |> text_content() =~
             "Bocchi the Rock!"

    assert html |> LazyHTML.query("#series-card-#{series.id}") |> text_content() =~ "Aki Hamazi"

    # The standalone manga appears in manga-list
    assert html |> LazyHTML.query_by_id("manga-#{standalone.id}") |> Enum.count() == 1

    # The individual chapters do NOT appear as standalone cards in the home grid
    assert html |> LazyHTML.query_by_id("manga-#{chapter1.id}") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("manga-#{chapter2.id}") |> Enum.count() == 0

    assert html
           |> LazyHTML.query("#manga-list #library-series-#{series.id}")
           |> Enum.count() == 1

    assert html |> LazyHTML.query("#manga-list #manga-#{standalone.id}") |> Enum.count() == 1
  end

  test "GET / orders the library grid by the newest manga or series chapter", %{conn: conn} do
    {:ok, series} = Mangas.create_original_series(%{name: "Frieren"})
    older = manga_fixture(%{title: "Older Story"})

    chapter = manga_fixture(%{title: "Chapter 1", original_series_id: series.id})
    newer = manga_fixture(%{title: "Newer Story"})

    timestamps = [
      {older, ~U[2026-01-01 00:00:00Z]},
      {chapter, ~U[2026-02-01 00:00:00Z]},
      {newer, ~U[2026-03-01 00:00:00Z]}
    ]

    for {manga, inserted_at} <- timestamps do
      manga |> Ecto.Changeset.change(inserted_at: inserted_at) |> Mangalixir.Repo.update!()
    end

    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    ids =
      html
      |> LazyHTML.query("#manga-list > [id]")
      |> LazyHTML.attribute("id")

    assert ids == ["manga-#{newer.id}", "library-series-#{series.id}", "manga-#{older.id}"]
  end

  test "GET /original-series/:original_series_name shows original series header and chapters, with link to parodies",
       %{
         conn: conn
       } do
    {:ok, series} =
      Mangas.create_original_series(%{
        name: "Frieren",
        display_title: "Sousou no Frieren",
        author: "Kanehito Yamada"
      })

    chapter1 =
      manga_fixture(%{
        title: "The Journey Begins",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

    parody =
      manga_fixture(%{
        title: "Frieren x Fern Fun",
        series: ["frieren"],
        original_series_id: nil
      })

    # Default view: header represents original series, list shows chapters
    conn = get(conn, ~p"/original-series/frieren")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    # Series header banner is shown representing original manga
    assert html |> LazyHTML.query_by_id("current-series-header") |> Enum.count() == 1

    assert html |> LazyHTML.query_by_id("current-series-header") |> text_content() =~
             "Sousou no Frieren"

    assert html |> LazyHTML.query_by_id("current-series-header") |> text_content() =~
             "Kanehito Yamada"

    assert html |> LazyHTML.query_by_id("series-original-chapters-count") |> text_content() =~
             "1 original chapter"

    assert html |> LazyHTML.query_by_id("series-view-parodies-link") |> Enum.count() == 1

    # Default list shows the official chapters
    assert html |> LazyHTML.query_by_id("manga-#{chapter1.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-#{parody.id}") |> Enum.count() == 0

    # Toggled view with ?view=parodies shows parodies
    conn_parodies = get(conn, ~p"/original-series/frieren?view=parodies")
    html_parodies = html_response(conn_parodies, 200) |> LazyHTML.from_fragment()

    assert html_parodies |> LazyHTML.query_by_id("current-series-header") |> Enum.count() == 1

    assert html_parodies
           |> LazyHTML.query_by_id("series-view-original-chapters-link")
           |> Enum.count() ==
             1

    assert html_parodies |> LazyHTML.query_by_id("manga-#{parody.id}") |> Enum.count() == 1
    assert html_parodies |> LazyHTML.query_by_id("manga-#{chapter1.id}") |> Enum.count() == 0
  end

  test "GET /mangas/:id for a chapter shows series navigation and chapter badge", %{conn: conn} do
    {:ok, series} = Mangas.create_original_series(%{name: "Chainsaw Man"})

    ch1 =
      manga_fixture(%{
        title: "Chapter 1",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

    ch2 =
      manga_fixture(%{
        title: "Chapter 2",
        original_series_id: series.id,
        chapter_number: Decimal.new("2")
      })

    conn = get(conn, ~p"/mangas/#{ch1}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-series-banner") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-chapter-badge") |> text_content() =~ "Chapter 1"
    assert html |> LazyHTML.query_by_id("next-chapter-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("prev-chapter-link") |> Enum.count() == 0

    conn2 = get(conn, ~p"/mangas/#{ch2}")
    html2 = html_response(conn2, 200) |> LazyHTML.from_fragment()
    assert html2 |> LazyHTML.query_by_id("prev-chapter-link") |> Enum.count() == 1
  end

  test "GET /mangas/:id for a parody shows link to original series on server", %{conn: conn} do
    {:ok, series} =
      Mangas.create_original_series(%{
        name: "Evangelion",
        display_title: "Neon Genesis Evangelion"
      })

    parody =
      manga_fixture(%{
        title: "Eva Parody",
        series: ["evangelion"],
        original_series_id: nil
      })

    conn = get(conn, ~p"/mangas/#{parody}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("original-series-link-#{series.id}") |> Enum.count() == 1

    assert html
           |> LazyHTML.query(
             "#original-series-link-#{series.id}[href='/original-series/evangelion']"
           )
           |> Enum.count() == 1
  end

  test "GET /mangas/:id for a parody does not show series navigation or adjacent chapter links",
       %{
         conn: conn
       } do
    parody =
      manga_fixture(%{
        title: "Standalone Parody",
        series: ["frieren"],
        original_series_id: nil
      })

    conn = get(conn, ~p"/mangas/#{parody}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-parody-badge") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-series-banner") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("next-chapter-link") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("prev-chapter-link") |> Enum.count() == 0
  end

  test "GET /mangas/:id for a non-parody manga does not show series navigation or adjacent chapter links",
       %{
         conn: conn
       } do
    standalone =
      manga_fixture(%{
        title: "Original Standalone Work",
        series: ["original"],
        original_series_id: nil
      })

    conn = get(conn, ~p"/mangas/#{standalone}")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-parody-badge") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("manga-series-banner") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("next-chapter-link") |> Enum.count() == 0
    assert html |> LazyHTML.query_by_id("prev-chapter-link") |> Enum.count() == 0
  end

  test "GET /original-series/:original_series_name when no parodies exist renders empty parodies state with CTA to original chapters",
       %{
         conn: conn
       } do
    {:ok, series} = Mangas.create_original_series(%{name: "Solo Leveling"})

    _ch1 =
      manga_fixture(%{
        title: "Chapter 1",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

    conn = get(conn, ~p"/original-series/solo_leveling?view=parodies")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("current-series-header") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-series-parodies") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-parodies-view-original-link") |> Enum.count() == 1
  end

  test "GET /mangas/:id/pages/:page shows next chapter link on last page only for original chapters",
       %{
         conn: conn
       } do
    {:ok, series} = Mangas.create_original_series(%{name: "Bleach"})

    ch1 =
      manga_fixture(%{
        title: "Death & Strawberry",
        original_series_id: series.id,
        chapter_number: Decimal.new("1"),
        files: ["/uploads/ch1-p1.jpg", "/uploads/ch1-p2.jpg"]
      })

    ch2 =
      manga_fixture(%{
        title: "Starter",
        original_series_id: series.id,
        chapter_number: Decimal.new("2"),
        files: ["/uploads/ch2-p1.jpg"]
      })

    parody =
      manga_fixture(%{
        title: "Bleach Parody",
        series: ["bleach"],
        original_series_id: nil,
        files: ["/uploads/parody-p1.jpg", "/uploads/parody-p2.jpg"]
      })

    # Page 1 of ch1 does not show next chapter link
    conn_p1 = get(conn, ~p"/mangas/#{ch1}/pages/1")
    html_p1 = html_response(conn_p1, 200) |> LazyHTML.from_fragment()
    assert html_p1 |> LazyHTML.query_by_id("reader-next-chapter-link") |> Enum.count() == 0

    # Page 2 (last page) of ch1 shows next chapter link pointing to ch2
    conn_p2 = get(conn, ~p"/mangas/#{ch1}/pages/2")
    html_p2 = html_response(conn_p2, 200) |> LazyHTML.from_fragment()
    assert html_p2 |> LazyHTML.query_by_id("reader-next-chapter-link") |> Enum.count() == 1

    assert html_p2
           |> LazyHTML.query("#reader-next-chapter-link[href='/mangas/#{ch2.id}/pages/1']")
           |> Enum.count() == 1

    # Last page of a parody never shows next chapter link
    conn_parody = get(conn, ~p"/mangas/#{parody}/pages/2")
    html_parody = html_response(conn_parody, 200) |> LazyHTML.from_fragment()
    assert html_parody |> LazyHTML.query_by_id("reader-next-chapter-link") |> Enum.count() == 0
  end

  defp series_fixture(attrs) do
    {:ok, series} =
      attrs |> Enum.into(%{name: "Sample Series"}) |> Mangas.create_original_series()

    series
  end

  defp manga_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        title: "Dawn Runner",
        artists: ["Akira Lane"],
        description: "A short manga.",
        circle: "Moon Press",
        tags: ["action"],
        type: "manga",
        language: "english",
        files: ["/uploads/page-1.jpg"],
        series: ["Original"],
        characters: ["Mika"]
      })

    {:ok, manga} = Mangas.create_manga(attrs)

    Mangas.get_manga!(manga.id)
  end

  defp manga_field_fixture(attrs) do
    {:ok, field} = MangaFields.create_manga_field(attrs)

    field
  end

  defp text_content(lazy_html) do
    lazy_html
    |> LazyHTML.text()
    |> String.trim()
  end

  defp page_upload_fixture(filename, upload_filename \\ nil) do
    upload_fixture(filename, upload_filename || filename, "image", "image/png")
  end

  defp text_upload_fixture(filename, upload_filename, content) do
    upload_fixture(filename, upload_filename, content, "text/plain")
  end

  defp upload_fixture(filename, upload_filename, content, content_type) do
    path =
      System.tmp_dir!()
      |> Path.join("mangalixir-page-#{System.unique_integer([:positive])}-#{filename}")

    File.write!(path, content)

    %Plug.Upload{
      path: path,
      filename: upload_filename,
      content_type: content_type
    }
  end
end
