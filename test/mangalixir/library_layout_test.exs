defmodule Mangalixir.LibraryLayoutTest do
  use Mangalixir.DataCase

  import Ecto.Query

  alias Mangalixir.Library
  alias Mangalixir.LibraryLayout
  alias Mangalixir.LibraryScan
  alias Mangalixir.LibraryScan.Scan
  alias Mangalixir.MangaImports
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries

  setup do
    library_dir =
      Path.join(System.tmp_dir!(), "mangalixir-layout-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library_dir)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    %{library: library_dir}
  end

  defp put_file(library, path, content \\ "image") do
    path = Path.join(library, path)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
    path
  end

  defp image_upload(library) do
    path = put_file(library, "upload-#{System.unique_integer([:positive])}")
    %Plug.Upload{path: path, filename: "1.png", content_type: "image/png"}
  end

  defp legacy_manga!(library, attrs) do
    {:ok, manga} = Mangas.create_manga(attrs)
    put_file(library, "mangas/#{manga.id}/0001.png")

    Manga
    |> where([manga_row], manga_row.id == ^manga.id)
    |> Repo.update_all(
      set: [source_path: "mangas/#{manga.id}", files: ["/uploads/mangas/#{manga.id}/0001.png"]]
    )

    manga
  end

  describe "migrate/0" do
    test "moves uploads and covers named after ids to folders named after titles", %{
      library: library
    } do
      {:ok, series} = Mangas.create_original_series(%{name: "Neon Tide"})
      put_file(library, "series/0b0a7c1e.png", "cover")

      OriginalSeries
      |> where([row], row.id == ^series.id)
      |> Repo.update_all(set: [cover: "/uploads/series/0b0a7c1e.png"])

      standalone = legacy_manga!(library, %{"title" => "Moon Drift"})

      chapter =
        legacy_manga!(library, %{
          "title" => "Chapter 1",
          "original_series_id" => series.id,
          "chapter_number" => 1
        })

      assert LibraryLayout.migrate() == %{mangas: 2, covers: 1}

      assert %Manga{
               source_path: "mangas/Moon Drift",
               files: ["/uploads/mangas/Moon%20Drift/0001.png"]
             } =
               Repo.reload!(standalone)

      assert Repo.reload!(chapter).source_path == "series/Neon Tide/Chapter 1"
      assert File.regular?(Path.join(library, "series/Neon Tide/Chapter 1/0001.png"))
      refute File.exists?(Path.join(library, "mangas/#{standalone.id}"))

      assert "/uploads/series/Neon%20Tide/cover.png?v=" <> _version = Repo.reload!(series).cover
      assert File.read!(Path.join(library, "series/Neon Tide/cover.png")) == "cover"

      assert LibraryLayout.migrate() == %{mangas: 0, covers: 0}
    end
  end

  describe "renaming a series" do
    test "moves its folder and the paths of its chapters and cover", %{library: library} do
      {:ok, series} =
        Mangas.create_original_series(%{name: "Neon Tide", cover_file: image_upload(library)})

      {:ok, chapter} =
        Mangas.create_manga(%{"title" => "One", "original_series_id" => series.id})

      {:ok, chapter} = MangaImports.persist_page_uploads(chapter, [image_upload(library)])
      assert chapter.source_path == "series/Neon Tide/One"

      {:ok, renamed} = Mangas.update_original_series(series, %{display_title: "Neon Tide DX"})

      assert "/uploads/series/Neon%20Tide%20DX/cover.png?v=" <> _version = renamed.cover

      assert %Manga{
               source_path: "series/Neon Tide DX/One",
               files: ["/uploads/series/Neon%20Tide%20DX/One/0001.png"]
             } = Repo.reload!(chapter)

      assert File.regular?(Path.join(library, "series/Neon Tide DX/One/0001.png"))
      refute File.exists?(Path.join(library, "series/Neon Tide"))
    end

    test "is refused when the new folder is taken", %{library: library} do
      {:ok, series} =
        Mangas.create_original_series(%{name: "Neon Tide", cover_file: image_upload(library)})

      File.mkdir_p!(Path.join(library, "series/Moon Drift"))

      assert {:error, %Ecto.Changeset{errors: [display_title: _taken]}} =
               Mangas.update_original_series(series, %{display_title: "Moon Drift"})

      assert Repo.reload!(series).display_title == "Neon Tide"
      assert File.dir?(Path.join(library, "series/Neon Tide"))
    end
  end

  describe "the scan of series/" do
    test "takes a series folder for its series, and its cover for no manga", %{library: library} do
      {:ok, series} =
        Mangas.create_original_series(%{
          name: "neon_tide",
          display_title: "Neon Tide: Rebirth",
          cover_file: image_upload(library)
        })

      put_file(library, "series/Neon Tide Rebirth/Chapter 2/01.png")

      assert {:ok, %Scan{} = scan} = LibraryScan.start_scan()
      assert %Scan{created: 1, failed: 0} = Repo.get!(Scan, scan.id)

      assert [%Manga{source_path: "series/Neon Tide Rebirth/Chapter 2"} = chapter] =
               Repo.all(Manga)

      assert chapter.original_series_id == series.id
      assert Library.page_files("series/Neon Tide Rebirth") == ["cover.png"]
    end
  end
end
