defmodule MangalixirWeb.ArchivePagesTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.Library

  setup {Mangalixir.LibraryFixtures, :tmp_library}

  setup %{library: library} do
    write_cbz!(Path.join(library, "Neon Tide/Chapter 1.cbz"), [
      {"01.png", "page 1"},
      {"extra/página 2.jpg", "page 2"}
    ])

    :ok
  end

  test "serves the pages of a CBZ", %{conn: conn} do
    conn = get(conn, "/uploads/Neon%20Tide/Chapter%201.cbz/01.png")

    assert response(conn, 200) == "page 1"
    assert response_content_type(conn, :png)
    assert [etag] = get_resp_header(conn, "etag")

    assert build_conn()
           |> put_req_header("if-none-match", etag)
           |> get("/uploads/Neon%20Tide/Chapter%201.cbz/01.png")
           |> response(304)
  end

  test "serves the pages at the URLs the library gives them", %{conn: conn} do
    [_first, url] = Library.page_urls("Neon Tide/Chapter 1.cbz", ["01.png", "extra/página 2.jpg"])

    assert conn |> get(url) |> response(200) == "page 2"
  end

  test "answers 404 for a page the archive doesn't have", %{conn: conn} do
    assert conn |> get("/uploads/Neon%20Tide/Chapter%201.cbz/09.png") |> response(404)
  end

  test "leaves the other files of the library to Plug.Static", %{conn: conn, library: library} do
    File.write!(Path.join(library, "Neon Tide/cover.png"), "cover")

    assert conn |> get("/uploads/Neon%20Tide/cover.png") |> response(200) == "cover"
  end

  test "serves the images of an EPUB and never its documents", %{conn: conn, library: library} do
    write_epub!(Path.join(library, "Novel.epub"),
      sections: [{"chapter1.xhtml", "<script>alert(1)</script>"}],
      images: ["Images/cover.jpg"],
      entries: [{"OEBPS/evil.svg", "<svg onload='alert(1)'/>"}]
    )

    [image, document, svg] =
      Library.page_urls("Novel.epub", [
        "OEBPS/Images/cover.jpg",
        "OEBPS/chapter1.xhtml",
        "OEBPS/evil.svg"
      ])

    conn = get(conn, image)
    assert response(conn, 200) == "image Images/cover.jpg"
    assert response_content_type(conn, :jpeg)
    assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]

    assert build_conn() |> get(document) |> response(404)
    assert build_conn() |> get(svg) |> response(404)
  end

  @tag :pdf
  test "serves the pages of a PDF as JPEGs", %{conn: conn, library: library} do
    write_pdf!(Path.join(library, "Moon Drift.pdf"), 2)

    conn = get(conn, "/uploads/Moon%20Drift.pdf/2.jpg")

    assert <<0xFF, 0xD8, _rest::binary>> = response(conn, 200)
    assert response_content_type(conn, :jpg)
  end
end
