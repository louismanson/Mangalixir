defmodule Mangalixir.MangaImportsTest do
  use Mangalixir.DataCase

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.Library
  alias Mangalixir.LibraryScan
  alias Mangalixir.LibraryScan.Scan
  alias Mangalixir.MangaImports
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga

  setup do
    library_dir =
      Path.join(System.tmp_dir!(), "mangalixir-imports-#{System.unique_integer([:positive])}")

    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    %{library: library_dir}
  end

  defp image_upload(library, filename) do
    path = Path.join(library, "upload-#{System.unique_integer([:positive])}")
    File.mkdir_p!(library)
    File.write!(path, "image")

    %Plug.Upload{path: path, filename: filename, content_type: "image/png"}
  end

  defp novel!(title, opts \\ []) do
    {:ok, manga} =
      MangaImports.create_with_ebook(%{
        "title" => title,
        "ebook_file" => epub_upload("Novel.epub", opts)
      })

    manga
  end

  describe "check_ebook/1" do
    test "takes a readable EPUB and no upload at all" do
      assert MangaImports.check_ebook(epub_upload("Novel.EPUB")) == :ok
      assert MangaImports.check_ebook(nil) == :ok
      assert MangaImports.check_ebook("") == :ok
    end

    test "refuses another file, whatever its name", %{library: library} do
      assert MangaImports.check_ebook(epub_upload("Novel.zip")) == {:error, :not_epub}

      assert MangaImports.check_ebook(image_upload(library, "Novel.epub")) ==
               {:error, :not_epub}
    end
  end

  describe "create_with_ebook/1" do
    test "stores the EPUB with the metadata of the book", %{library: library} do
      upload =
        epub_upload("[Someone] novel.epub",
          images: ["cover.jpg"],
          metadata: """
          <dc:title>Neon Tide</dc:title><dc:creator>Mina Fox</dc:creator>
          <meta name="cover" content="cover-jpg"/>
          """
        )

      {:ok, manga} = MangaImports.create_with_ebook(%{"title" => "", "ebook_file" => upload})

      assert manga.title == "Neon Tide"
      assert manga.artists == ["mina_fox"]
      assert manga.type == "light_novel"
      assert manga.format == "ebook"
      assert manga.source_path == "ebooks/Neon Tide.epub"
      assert manga.files == ["/uploads/ebooks/Neon%20Tide.epub/OEBPS%2Fchapter1.xhtml"]
      assert manga.cover == "/uploads/ebooks/Neon%20Tide.epub/OEBPS%2Fcover.jpg"
      assert manga.metadata_provider == "epub"
      assert manga.metadata_status == nil
      assert is_binary(manga.content_signature)
      assert File.regular?(Path.join(library, manga.source_path))
      refute Manga.scanned?(manga)
    end

    test "titles a book without metadata after its file" do
      {:ok, manga} =
        MangaImports.create_with_ebook(%{
          "title" => "",
          "ebook_file" => epub_upload("Neon Tide.epub")
        })

      assert manga.title == "Neon Tide"
    end

    test "keeps what the admin typed" do
      assert %Manga{title: "Typed"} = novel!("Typed", metadata: "<dc:title>Book</dc:title>")
    end

    test "leaves nothing for the scan to import or remove" do
      manga = novel!("Novel")

      assert {:ok, scan} = LibraryScan.start_scan()
      assert %Scan{created: 0, removed: 0, updated: 0} = Repo.get!(Scan, scan.id)
      assert Repo.reload!(manga).title == "Novel"
    end

    test "is deleted with its manga", %{library: library} do
      manga = novel!("Novel")
      {:ok, _manga} = Mangas.delete_manga(manga)

      refute File.exists?(Path.join(library, manga.source_path))
    end
  end

  describe "replacing the pages" do
    test "with an EPUB removes the folder of images", %{library: library} do
      {:ok, manga} = Mangas.create_manga(%{"title" => "Neon Tide"})
      {:ok, manga} = MangaImports.persist_page_uploads(manga, [image_upload(library, "1.png")])
      assert File.dir?(Path.join(library, "mangas/Neon Tide"))

      {:ok, manga} = MangaImports.persist_ebook_upload(manga, epub_upload("Novel.epub"))

      assert manga.format == "ebook"
      assert manga.source_path == "ebooks/Neon Tide.epub"
      refute File.exists?(Path.join(library, "mangas/Neon Tide"))
    end

    test "with images removes the EPUB", %{library: library} do
      manga = novel!("Novel", images: ["a.jpg"], sections: [{"a.xhtml", ~s(<img src="a.jpg"/>)}])
      assert manga.cover

      {:ok, manga} = MangaImports.persist_page_uploads(manga, [image_upload(library, "1.png")])

      assert manga.format == "images"
      assert manga.cover == nil
      assert manga.source_path == "mangas/Novel"
      assert manga.files == ["/uploads/mangas/Novel/0001.png"]
      refute File.exists?(Path.join(library, "ebooks/Novel.epub"))
    end

    test "keeps the pages when the number is taken in the other format", %{library: library} do
      {:ok, series} = Mangas.create_original_series(%{name: "Neon Tide"})
      attrs = %{"title" => "One", "original_series_id" => series.id, "chapter_number" => 1}

      {:ok, chapter} = Mangas.create_manga(attrs)

      {:ok, chapter} =
        MangaImports.persist_page_uploads(chapter, [image_upload(library, "1.png")])

      {:ok, _novel} = Mangas.create_manga(attrs, %{format: "ebook"})

      assert {:error, %Ecto.Changeset{errors: [chapter_number: _taken]}} =
               MangaImports.persist_ebook_upload(chapter, epub_upload("Novel.epub"))

      assert chapter.source_path == "series/Neon Tide/One"
      assert Library.page_files("series/Neon Tide/One") == ["0001.png"]
      refute File.exists?(Path.join(library, "series/Neon Tide/One.epub"))
    end

    test "numbers a title already taken", %{library: library} do
      {:ok, first} = Mangas.create_manga(%{"title" => "Neon Tide"})
      {:ok, second} = Mangas.create_manga(%{"title" => "Neon: Tide"})

      {:ok, first} = MangaImports.persist_page_uploads(first, [image_upload(library, "1.png")])
      {:ok, second} = MangaImports.persist_page_uploads(second, [image_upload(library, "1.png")])

      assert first.source_path == "mangas/Neon Tide"
      assert second.source_path == "mangas/Neon Tide (2)"
    end
  end

  describe "import_many_page_uploads/2" do
    test "imports each EPUB next to the folders", %{library: library} do
      uploads = [
        image_upload(library, "Mangas/Moon Drift/01.png"),
        epub_upload("Mangas/Neon Tide.epub"),
        epub_upload("Mangas/Novels/Deep Tide.epub"),
        %{image_upload(library, "Mangas/Broken.epub") | content_type: "application/epub+zip"}
      ]

      assert MangaImports.import_many_page_uploads(uploads) == %{
               imported_count: 3,
               skipped_count: 1
             }

      assert Mangas.list_mangas() |> Enum.map(&{&1.title, &1.format}) |> Enum.sort() == [
               {"Deep Tide", "ebook"},
               {"Moon Drift", "images"},
               {"Neon Tide", "ebook"}
             ]
    end

    test "numbers the novels of a series apart from its chapters", %{library: library} do
      {:ok, series} = Mangas.create_original_series(%{name: "Neon Tide"})

      uploads = [
        image_upload(library, "Neon Tide/Chapter 1/01.png"),
        epub_upload("Neon Tide/Volume 1.epub")
      ]

      assert %{imported_count: 2} = MangaImports.import_many_page_uploads(uploads, series.id)

      assert [chapter] = Mangas.list_chapters_for_original_series(series, format: "images")
      assert [novel] = Mangas.list_chapters_for_original_series(series, format: "ebook")
      assert Decimal.equal?(chapter.chapter_number, 1)
      assert Decimal.equal?(novel.chapter_number, 1)

      assert Mangas.get_adjacent_chapters(novel) == {nil, nil}

      assert %{chapter_count: 1, novel_count: 1} =
               Mangas.get_original_series_by_name!("neon_tide")
    end
  end
end
