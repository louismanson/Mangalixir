defmodule MangalixirWeb.ThumbnailsTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.ArchiveFixtures

  alias Vix.Vips.Image
  alias Vix.Vips.Operation

  setup do
    library_dir =
      System.tmp_dir!()
      |> Path.join("mangalixir-thumbnails-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library_dir)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    {:ok, black} = Operation.black(1200, 1800)
    {:ok, jpeg} = Image.write_to_buffer(black, ".jpg")

    write_cbz!(Path.join(library_dir, "Neon Tide/Chapter 1.cbz"), [
      {"01.jpg", jpeg},
      {"02.jpg", "not an image"}
    ])

    File.write!(Path.join(library_dir, "Neon Tide/cover.jpg"), jpeg)

    %{library: library_dir}
  end

  defp width(webp) do
    {:ok, image} = Image.new_from_buffer(webp)
    Image.width(image)
  end

  test "serves a small WebP of a page of a CBZ", %{conn: conn} do
    conn = get(conn, "/thumbs/Neon%20Tide/Chapter%201.cbz/01.jpg")

    assert response_content_type(conn, :webp)
    assert conn |> response(200) |> width() == 480
    assert [etag] = get_resp_header(conn, "etag")

    assert build_conn()
           |> put_req_header("if-none-match", etag)
           |> get("/thumbs/Neon%20Tide/Chapter%201.cbz/01.jpg")
           |> response(304)
  end

  test "serves a small WebP of an image file", %{conn: conn} do
    conn = get(conn, "/thumbs/Neon%20Tide/cover.jpg?v=1")

    assert response_content_type(conn, :webp)
    assert conn |> response(200) |> width() == 480
  end

  test "redirects to the original when it can't be made smaller", %{conn: conn} do
    conn = get(conn, "/thumbs/Neon%20Tide/Chapter%201.cbz/02.jpg")

    assert redirected_to(conn, 302) == "/uploads/Neon%20Tide/Chapter%201.cbz/02.jpg"
  end

  test "is not found for a missing image", %{conn: conn} do
    assert conn |> get("/thumbs/Neon%20Tide/missing.jpg") |> response(404)
    assert build_conn() |> get("/thumbs/Neon%20Tide/Chapter%201.cbz/09.jpg") |> response(404)
    assert build_conn() |> get("/thumbs/..%2F..%2Fetc/passwd.jpg") |> response(404)
  end
end
