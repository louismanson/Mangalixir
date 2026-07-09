defmodule HitoFakWeb.PageControllerTest do
  use HitoFakWeb.ConnCase

  alias HitoFak.MangaFields
  alias HitoFak.Mangas

  test "GET / renders the public manga list empty state", %{conn: conn} do
    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-manga-list") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-link") |> Enum.count() == 1
  end

  test "GET / renders mangas from the database", %{conn: conn} do
    manga = manga_fixture()

    conn = get(conn, ~p"/")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-#{manga.id}") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("empty-manga-list") |> Enum.count() == 0
  end

  test "GET /admin renders the admin home", %{conn: conn} do
    conn = get(conn, ~p"/admin")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("admin-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("new-manga-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-form") |> Enum.count() == 0
  end

  test "GET /admin/mangas/new renders the manga form", %{conn: conn} do
    manga_field_fixture(%{kind: "artist", name: "Mina Fox"})

    conn = get(conn, ~p"/admin/mangas/new")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("new-manga-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("back-to-admin-link") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manage-manga-fields-link") |> Enum.count() == 1
  end

  test "GET /admin/manga-fields renders catalog management", %{conn: conn} do
    manga_field_fixture(%{kind: "language", name: "spanish"})

    conn = get(conn, ~p"/admin/manga-fields")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("manga-fields-page") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-form") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("manga-field-list-language") |> Enum.count() == 1
  end

  test "POST /admin/manga-fields creates a selectable field", %{conn: conn} do
    conn =
      post(conn, ~p"/admin/manga-fields", %{
        "manga_field" => %{"kind" => "series", "name" => "Original"}
      })

    assert redirected_to(conn) == ~p"/admin/manga-fields"
    assert [field] = MangaFields.list_manga_fields("series")
    assert field.name == "Original"
  end

  test "GET /admin keeps the static admin panel when mangas exist", %{conn: conn} do
    manga = manga_fixture()

    conn = get(conn, ~p"/admin")
    html = html_response(conn, 200) |> LazyHTML.from_fragment()

    assert html |> LazyHTML.query_by_id("admin-home") |> Enum.count() == 1
    assert html |> LazyHTML.query_by_id("admin-manga-#{manga.id}") |> Enum.count() == 0
  end

  test "POST /admin/mangas creates a manga from the admin form", %{conn: conn} do
    conn =
      post(conn, ~p"/admin/mangas", %{
        "manga" => %{
          "title" => "Neon Tide",
          "artists" => ["Mina Fox", "Sol River"],
          "description" => "A compact test manga.",
          "circle" => "Wave Room",
          "tags" => ["cyberpunk", "adventure"],
          "type" => "manga",
          "language" => "spanish",
          "files" => "/uploads/neon-1.jpg\n/uploads/neon-2.jpg",
          "parodys" => ["Original"],
          "characters" => ["Lua", "Kai"]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    assert [manga] = Mangas.list_mangas()
    assert manga.title == "Neon Tide"
    assert manga.artists == ["Mina Fox", "Sol River"]
    assert manga.tags == ["cyberpunk", "adventure"]
    assert manga.files == ["/uploads/neon-1.jpg", "/uploads/neon-2.jpg"]
    assert manga.characters == ["Lua", "Kai"]
  end

  test "POST /admin/mangas renders errors when the manga is invalid", %{conn: conn} do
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
        parodys: ["Original"],
        characters: ["Mika"]
      })

    {:ok, manga} = Mangas.create_manga(attrs)

    manga
  end

  defp manga_field_fixture(attrs) do
    {:ok, field} = MangaFields.create_manga_field(attrs)

    field
  end
end
