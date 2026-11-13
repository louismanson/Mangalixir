defmodule MangalixirWeb.ScannedMangaTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.AccountsFixtures

  alias Mangalixir.Library
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga

  setup do
    library_dir =
      System.tmp_dir!()
      |> Path.join("mangalixir-scanned-manga-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library_dir)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    folder = Path.join(library_dir, "Neon Tide")
    File.mkdir_p!(folder)
    File.write!(Path.join(folder, "01.png"), "page")

    {:ok, manga} =
      Mangas.create_manga(
        %{"title" => "Neon Tide", "files" => Library.page_urls("Neon Tide", ["01.png"])},
        %{source_path: "Neon Tide", metadata_provider: "folder"}
      )

    %{
      folder: folder,
      manga: manga,
      library: library_dir,
      admin_conn: log_in_user(build_conn(), admin_user_fixture())
    }
  end

  test "the edit form of a scanned manga points at its folder instead of an upload", %{
    admin_conn: conn,
    manga: manga
  } do
    html = conn |> get(~p"/admin/mangas/#{manga}/edit") |> html_response(200)
    document = LazyHTML.from_fragment(html)

    assert document |> LazyHTML.query_by_id("manga-scanned-pages") |> Enum.count() == 1
    assert document |> LazyHTML.query_by_id("manga-page-files") |> Enum.count() == 0
  end

  test "an update keeps the pages of a scanned manga in its folder", %{
    admin_conn: conn,
    manga: manga,
    library: library
  } do
    path = Path.join(System.tmp_dir!(), "mangalixir-scanned-#{System.unique_integer()}.png")
    File.write!(path, "new page")

    conn =
      put(conn, ~p"/admin/mangas/#{manga}", %{
        "manga" => %{
          "title" => "Edited",
          "page_files" => [
            %Plug.Upload{path: path, filename: "Other/01.png", content_type: "image/png"}
          ]
        }
      })

    assert redirected_to(conn) == ~p"/admin"
    updated = Mangas.get_manga!(manga.id)

    assert updated.title == "Edited"
    assert updated.source_path == "Neon Tide"
    assert updated.files == manga.files
    refute File.exists?(Path.join([library, "mangas", "#{manga.id}"]))
  end

  test "deleting a scanned manga deletes its folder", %{
    admin_conn: conn,
    manga: manga,
    folder: folder
  } do
    conn = delete(conn, ~p"/admin/mangas/#{manga}")

    assert redirected_to(conn) == ~p"/admin"
    refute Mangalixir.Repo.get(Manga, manga.id)
    refute File.exists?(folder)
  end
end
