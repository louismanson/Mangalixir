defmodule HitoFakWeb.PageControllerTest do
  use HitoFakWeb.ConnCase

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
end
