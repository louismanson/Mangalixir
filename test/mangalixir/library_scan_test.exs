defmodule Mangalixir.LibraryScanTest do
  use Mangalixir.DataCase

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.Library
  alias Mangalixir.LibraryScan
  alias Mangalixir.LibraryScan.Scan
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga

  setup {Mangalixir.LibraryFixtures, :tmp_library}

  defp put_pages(library, folder, pages) do
    dir = Path.join(library, folder)
    File.mkdir_p!(dir)
    Enum.each(pages, &File.write!(Path.join(dir, &1), "page #{&1}"))
    dir
  end

  defp scan! do
    assert {:ok, %Scan{} = scan} = LibraryScan.start_scan()
    Repo.get!(Scan, scan.id)
  end

  defp manga_at!(path), do: Repo.get_by!(Manga, source_path: path)

  describe "start_scan/0" do
    test "imports a new folder as a manga whose pages stay in place", %{library: library} do
      put_pages(library, "[Mina Fox] Neon Tide (123)", ["02.png", "01.png", "notes.txt"])

      scan = scan!()

      assert %Scan{status: "completed", found: 1, created: 1, pending: 0, failed: 0} = scan
      manga = manga_at!("[Mina Fox] Neon Tide (123)")

      assert manga.id == 123
      assert manga.title == "Neon Tide"
      assert manga.artists == ["mina_fox"]
      assert manga.metadata_provider == "folder"
      assert is_binary(manga.content_signature)

      assert manga.files == [
               "/uploads/%5BMina%20Fox%5D%20Neon%20Tide%20%28123%29/01.png",
               "/uploads/%5BMina%20Fox%5D%20Neon%20Tide%20%28123%29/02.png"
             ]
    end

    test "imports a folder whose page urls are longer than 255 characters", %{
      library: library
    } do
      folder = "[やひろぽち] その着せ替え人形はHをする 第五巻 マイ・セクシー・ドレスアップ・ダーリン"
      put_pages(library, folder, ["01.png"])

      assert %Scan{created: 1, failed: 0} = scan!()
      assert [page_url] = manga_at!(folder).files
      assert String.length(page_url) > 255
    end

    test "keeps the whole title of a folder with a very long name", %{library: library} do
      title = String.trim(String.duplicate("Long Title ", 20))
      folder = "[Ana Ray] #{title} (456)"
      put_pages(library, folder, ["01.png"])

      assert %Scan{created: 1, failed: 0} = scan!()
      assert manga_at!(folder).title == title
    end

    test "reads the info.txt of the folder", %{library: library} do
      dir = put_pages(library, "Some Folder", ["01.png"])

      File.write!(Path.join(dir, "Info.TXT"), """
      Title: Sea Glass
      Artists: Ana Ray
      Tags: female:yuri
      """)

      assert %Scan{created: 1} = scan!()
      manga = manga_at!("Some Folder")

      assert manga.title == "Sea Glass"
      assert manga.artists == ["ana_ray"]
      assert manga.tags == ["female:yuri"]
      assert manga.metadata_provider == "info_txt"
    end

    test "does nothing new when nothing changed", %{library: library} do
      put_pages(library, "Neon Tide", ["01.png"])
      assert %Scan{created: 1} = scan!()

      assert %Scan{found: 1, created: 0, updated: 0, moved: 0, removed: 0} = scan!()
      assert Repo.aggregate(Manga, :count) == 1
    end

    test "refreshes the pages of a folder that changed", %{library: library} do
      dir = put_pages(library, "Neon Tide", ["01.png"])
      scan!()
      File.write!(Path.join(dir, "02.png"), "page 2")

      assert %Scan{updated: 1} = scan!()
      assert length(manga_at!("Neon Tide").files) == 2
    end

    test "deletes the manga of a folder that is gone", %{library: library} do
      put_pages(library, "Neon Tide", ["01.png"])
      dir = put_pages(library, "Moon Drift", ["01.png"])
      scan!()
      File.rm_rf!(dir)

      assert %Scan{removed: 1} = scan!()
      assert Repo.aggregate(Manga, :count) == 1
    end

    test "deletes the manga of a folder left without pages", %{library: library} do
      put_pages(library, "Neon Tide", ["01.png"])
      dir = put_pages(library, "Moon Drift", ["01.png"])
      scan!()
      File.rm!(Path.join(dir, "01.png"))

      assert %Scan{removed: 1} = scan!()
      refute Repo.get_by(Manga, source_path: "Moon Drift")
    end

    test "keeps the manga of a folder that was renamed", %{library: library} do
      dir = put_pages(library, "Neon Tide", ["01.png", "02.png"])
      put_pages(library, "Moon Drift", ["01.png"])
      scan!()
      manga = manga_at!("Neon Tide")
      {:ok, _manga} = Mangas.update_manga(manga, %{title: "Edited title"})
      File.mkdir_p!(Path.join(library, "Moved"))
      File.rename!(dir, Path.join(library, "Moved/Neon Tide v2"))

      assert %Scan{moved: 1, removed: 0, created: 0} = scan!()
      moved = Repo.get!(Manga, manga.id)

      assert moved.source_path == "Moved/Neon Tide v2"
      assert moved.title == "Edited title"
      assert hd(moved.files) == "/uploads/Moved/Neon%20Tide%20v2/01.png"
    end

    test "aborts without deleting anything when the library looks unmounted", %{
      library: library
    } do
      dir = put_pages(library, "Neon Tide", ["01.png"])
      scan!()
      File.rm_rf!(dir)

      assert %Scan{status: "aborted", removed: 0, errors: [%{"message" => message}]} = scan!()
      assert message =~ "empty"
      assert Repo.aggregate(Manga, :count) == 1
    end

    test "aborts when the library folder is missing", %{library: library} do
      File.rm_rf!(library)

      assert %Scan{status: "aborted"} = scan!()
    end

    test "creates the manga with another id when its id is taken, and warns", %{
      library: library
    } do
      {:ok, taken} = Mangas.create_manga(%{id: 123, title: "Already here"})
      put_pages(library, "[Mina Fox] Neon Tide (123)", ["01.png"])

      assert %Scan{created: 1, warnings: [%{"message" => message}]} = scan!()
      manga = manga_at!("[Mina Fox] Neon Tide (123)")

      assert manga.id != 123
      assert message =~ "id 123 is taken"
      assert Repo.get!(Manga, taken.id).title == "Already here"
    end

    test "imports a folder inside an original series folder as a chapter", %{library: library} do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto", status: "ongoing"})
      put_pages(library, "Naruto/Chapter 5", ["01.png"])

      assert %Scan{created: 1} = scan!()
      chapter = manga_at!("Naruto/Chapter 5")

      assert chapter.original_series_id == series.id
      assert Decimal.equal?(chapter.chapter_number, 5)
    end

    test "makes a folder of chapter folders an original series", %{library: library} do
      put_pages(library, "[Masashi Kishimoto] Naruto", ["01.png", "Cover.JPG"])
      put_pages(library, "[Masashi Kishimoto] Naruto/Chapter 1", ["01.png"])
      put_pages(library, "[Masashi Kishimoto] Naruto/Chapter 2", ["01.png"])
      put_pages(library, "[Masashi Kishimoto] Naruto/Extras", ["01.png"])

      assert %Scan{status: "completed", found: 3, created: 3, failed: 0} = scan!()
      assert Repo.aggregate(Manga, :count) == 3
      series = Mangas.get_original_series_by_name("Naruto")

      assert series.author == "Masashi Kishimoto"
      assert series.cover == "/uploads/%5BMasashi%20Kishimoto%5D%20Naruto/Cover.JPG"

      first = manga_at!("[Masashi Kishimoto] Naruto/Chapter 1")
      extras = manga_at!("[Masashi Kishimoto] Naruto/Extras")

      assert first.original_series_id == series.id
      assert Decimal.equal?(first.chapter_number, 1)
      assert first.artists == ["masashi_kishimoto"]
      assert Decimal.equal?(manga_at!("[Masashi Kishimoto] Naruto/Chapter 2").chapter_number, 2)
      assert extras.original_series_id == series.id
      assert extras.chapter_number == nil
      assert extras.title == "Extras"

      assert %Scan{found: 3, created: 0, removed: 0} = scan!()
      assert Repo.aggregate(Mangalixir.Mangas.OriginalSeries, :count) == 1
    end

    test "imports a series whose cover url is longer than 255 characters", %{library: library} do
      series_folder = "その着せ替え人形は恋をする・マイ・ドレスアップ・ダーリン"
      put_pages(library, series_folder, ["01.png", "cover.jpg"])
      put_pages(library, Path.join(series_folder, "第1話"), ["01.png"])

      assert %Scan{status: "completed", created: 1, failed: 0} = scan!()
      series = Mangas.get_original_series_by_name(series_folder)

      assert String.length(series.cover) > 255
      assert manga_at!(Path.join(series_folder, "第1話")).original_series_id == series.id
    end

    test "keeps a series name longer than 255 characters from the info.txt", %{
      library: library
    } do
      series = String.duplicate("very long parody series ", 12)
      dir = put_pages(library, "Some Folder", ["01.png"])
      File.write!(Path.join(dir, "info.txt"), "Title: Sea Glass\nSeries: #{series}\n")

      assert %Scan{created: 1, failed: 0} = scan!()
      assert [stored] = manga_at!("Some Folder").series
      assert String.length(stored) > 255
    end

    test "numbers the chapters of a series after their folder or info.txt", %{
      library: library
    } do
      put_pages(library, "Kaiju No. 8/Kaiju No. 8 - 012 [Group]", ["01.png"])
      put_pages(library, "Kaiju No. 8/Kaiju No. 8 Extra", ["01.png"])
      dir = put_pages(library, "Kaiju No. 8/Bonus", ["01.png"])
      File.write!(Path.join(dir, "info.txt"), "Chapter: 13")

      assert %Scan{created: 3, failed: 0} = scan!()

      assert Decimal.equal?(manga_at!("Kaiju No. 8/Kaiju No. 8 - 012 [Group]").chapter_number, 12)
      assert manga_at!("Kaiju No. 8/Kaiju No. 8 Extra").chapter_number == nil
      assert Decimal.equal?(manga_at!("Kaiju No. 8/Bonus").chapter_number, 13)
    end

    test "turns a manga folder into a series once it gets chapter folders", %{
      library: library
    } do
      put_pages(library, "Naruto", ["01.png"])
      assert %Scan{created: 1} = scan!()
      File.mkdir_p!(Path.join(library, "Naruto/Chapter 1"))

      File.rename!(
        Path.join(library, "Naruto/01.png"),
        Path.join(library, "Naruto/Chapter 1/01.png")
      )

      assert %Scan{moved: 1, created: 0, removed: 0} = scan!()
      chapter = manga_at!("Naruto/Chapter 1")

      assert chapter.original_series_id == Mangas.get_original_series_by_name("Naruto").id
      assert Decimal.equal?(chapter.chapter_number, 1)
    end

    test "moves a manga out of the way of a chapter number already taken", %{
      library: library
    } do
      put_pages(library, "Naruto/Chapter 1", ["01.png"])
      put_pages(library, "Loose", ["01.png", "02.png"])
      scan!()
      File.rename!(Path.join(library, "Loose"), Path.join(library, "Naruto/Ch 1"))

      assert %Scan{moved: 1} = scan!()
      moved = manga_at!("Naruto/Ch 1")

      assert moved.original_series_id == manga_at!("Naruto/Chapter 1").original_series_id
      assert moved.chapter_number == nil
    end

    test "looks up the metadata of folders without an info.txt and of new series", %{
      library: library
    } do
      put_pages(library, "Neon Tide", ["01.png"])
      dir = put_pages(library, "Sea Glass", ["01.png"])
      File.write!(Path.join(dir, "info.txt"), "Title: Sea Glass")
      put_pages(library, "Naruto/Chapter 1", ["01.png"])

      scan!()

      assert manga_at!("Neon Tide").metadata_status == "unavailable"
      assert manga_at!("Sea Glass").metadata_status == nil
      assert manga_at!("Naruto/Chapter 1").metadata_status == nil
      assert Mangas.get_original_series_by_name("Naruto").metadata_status == "unavailable"
    end

    test "leaves out the series covers and the upload folders of the app", %{library: library} do
      put_pages(library, "series", ["cover.png"])
      put_pages(library, "mangas/999", ["0001.png"])
      put_pages(library, "Neon Tide", ["01.png"])

      assert %Scan{found: 1, created: 1} = scan!()
      assert Repo.aggregate(Manga, :count) == 1
    end

    test "reports folders the library can't serve", %{library: library} do
      put_pages(library, "Re:Zero", ["01.png"])
      put_pages(library, "Neon Tide", ["01.png"])

      assert %Scan{created: 1, errors: [%{"path" => "Re:Zero"}]} = scan!()
    end

    test "refuses a second scan while one runs" do
      {:ok, _scan} =
        %Scan{}
        |> Scan.changeset(%{status: "running", started_at: DateTime.utc_now(:second)})
        |> Repo.insert()

      assert LibraryScan.start_scan() == {:error, :already_running}
    end

    @tag :capture_log
    test "counts an import that crashes as failed and still completes", %{library: library} do
      put_pages(library, "Crash Test", ["01.png"])
      put_pages(library, "Neon Tide", ["01.png"])
      Repo.query!("ALTER TABLE mangas ADD CONSTRAINT crash_test CHECK (title <> 'Crash Test')")

      scan = scan!()

      assert %Scan{status: "completed", pending: 0, created: 1, failed: 1} = scan
      assert [%{"path" => "Crash Test", "message" => message}] = scan.errors
      assert message =~ "crash_test"
    end

    @tag :capture_log
    test "fails the scan when the scan itself crashes", %{library: library} do
      put_pages(library, "Neon Tide", ["01.png"])
      Repo.query!("ALTER TABLE library_scans ADD CONSTRAINT crash_test CHECK (found = 0)")

      scan = scan!()

      assert %Scan{status: "failed", finished_at: %DateTime{}} = scan
      assert [%{"message" => "the scan crashed: " <> _reason}] = scan.errors
      assert {:ok, %Scan{}} = LibraryScan.start_scan()
    end
  end

  describe "expire_stale_scans/0" do
    test "fails the running scans with no progress for an hour" do
      stale = insert_running_scan!(DateTime.add(DateTime.utc_now(:second), -61, :minute))

      assert LibraryScan.expire_stale_scans() == 1

      assert %Scan{status: "failed", finished_at: %DateTime{}, errors: [_error]} =
               Repo.get!(Scan, stale.id)

      assert {:ok, %Scan{}} = LibraryScan.start_scan()
    end

    test "leaves a scan that is making progress" do
      scan = insert_running_scan!(DateTime.add(DateTime.utc_now(:second), -5, :minute))

      assert LibraryScan.expire_stale_scans() == 0
      assert %Scan{status: "running"} = Repo.get!(Scan, scan.id)
    end
  end

  defp insert_running_scan!(updated_at) do
    %Scan{}
    |> Scan.changeset(%{status: "running", started_at: updated_at})
    |> Ecto.Changeset.force_change(:updated_at, updated_at)
    |> Repo.insert!()
  end

  describe "start_scan/0 with EPUBs" do
    @novel [
      images: ["cover.jpg"],
      metadata: """
      <dc:title>Neon Tide, Vol. 1</dc:title><dc:creator>Mina Fox</dc:creator>
      <dc:language>en</dc:language><meta name="cover" content="cover-jpg"/>
      """
    ]

    test "imports an EPUB as an ebook with its metadata", %{library: library} do
      write_epub!(Path.join(library, "Neon.epub"), @novel)

      assert %Scan{found: 1, created: 1, failed: 0, errors: []} = scan!()
      manga = manga_at!("Neon.epub")

      assert manga.title == "Neon Tide, Vol. 1"
      assert manga.artists == ["mina_fox"]
      assert manga.language == "english"
      assert manga.type == "ebook"
      assert manga.format == "ebook"
      assert manga.files == ["/uploads/Neon.epub/OEBPS%2Fchapter1.xhtml"]
      assert manga.cover == "/uploads/Neon.epub/OEBPS%2Fcover.jpg"
      assert manga.metadata_provider == "epub"
      assert manga.metadata_status == nil

      assert %Scan{created: 0, updated: 0} = scan!()
    end

    test "keeps the novels and the chapters of a series apart", %{library: library} do
      put_pages(library, "Neon Tide/Chapter 1", ["01.png"])
      put_pages(library, "Neon Tide/Chapter 2", ["01.png"])
      write_epub!(Path.join(library, "Neon Tide/Volume 1.epub"))
      write_epub!(Path.join(library, "Neon Tide/Neon Tide 02.epub"))

      assert %Scan{created: 4, failed: 0} = scan!()
      series = Mangas.get_original_series_by_name!("Neon Tide")
      assert %{chapter_count: 2, novel_count: 2} = series

      volume = manga_at!("Neon Tide/Volume 1.epub")
      second = manga_at!("Neon Tide/Neon Tide 02.epub")
      chapter = manga_at!("Neon Tide/Chapter 1")

      assert Decimal.equal?(volume.chapter_number, 1)
      assert Decimal.equal?(second.chapter_number, 2)
      assert volume.type == "ebook"
      assert {nil, %{id: next}} = Mangas.get_adjacent_chapters(volume)
      assert next == second.id
      assert {nil, %{source_path: "Neon Tide/Chapter 2"}} = Mangas.get_adjacent_chapters(chapter)
    end

    test "follows a moved EPUB, with its cover and its number", %{library: library} do
      put_pages(library, "Neon Tide/Chapter 1", ["01.png"])
      epub = write_epub!(Path.join(library, "Volume 1.epub"), @novel)
      scan!()
      manga = manga_at!("Volume 1.epub")

      File.rename!(epub, Path.join(library, "Neon Tide/Volume 1.epub"))
      assert %Scan{moved: 1, created: 0, removed: 0} = scan!()

      moved = manga_at!("Neon Tide/Volume 1.epub")
      assert moved.id == manga.id
      assert moved.cover == "/uploads/Neon%20Tide/Volume%201.epub/OEBPS%2Fcover.jpg"
      assert Decimal.equal?(moved.chapter_number, 1)
    end

    test "takes the new sections and cover of a changed EPUB", %{library: library} do
      epub = write_epub!(Path.join(library, "Neon.epub"))
      scan!()
      assert manga_at!("Neon.epub").cover == nil

      write_epub!(
        epub,
        [sections: [{"a.xhtml", "<p>a</p>"}, {"b.xhtml", "<p>b</p>"}]] ++ @novel
      )

      assert %Scan{updated: 1} = scan!()
      manga = manga_at!("Neon.epub")
      assert length(manga.files) == 2
      assert manga.cover == "/uploads/Neon.epub/OEBPS%2Fcover.jpg"
    end

    test "imports a fixed layout as a manga of images", %{library: library} do
      write_epub!(Path.join(library, "Neon.epub"),
        sections: [{"1.xhtml", ~s(<img src="1.jpg"/>)}],
        images: ["1.jpg"],
        metadata: ~s(<meta property="rendition:layout">pre-paginated</meta>)
      )

      assert %Scan{created: 1} = scan!()

      assert %Manga{format: "images", cover: nil, files: ["/uploads/Neon.epub/OEBPS%2F1.jpg"]} =
               manga_at!("Neon.epub")
    end

    test "reports an EPUB it can't read and keeps its manga", %{library: library} do
      epub = write_epub!(Path.join(library, "Neon.epub"))
      scan!()
      File.write!(epub, "broken")

      assert %Scan{removed: 0, errors: [%{"path" => "Neon.epub", "message" => message}]} = scan!()
      assert message =~ "not a readable EPUB"
      assert manga_at!("Neon.epub")
    end
  end

  describe "start_scan/0 with archives" do
    test "imports a CBZ as a manga with the metadata of its ComicInfo.xml", %{library: library} do
      write_cbz!(Path.join(library, "[Mina Fox] Neon Tide.cbz"), [
        {"02.png", "page 2"},
        {"01.png", "page 1"},
        {"ComicInfo.xml",
         "<ComicInfo><Summary>A story.</Summary><Tags>female:glasses</Tags></ComicInfo>"}
      ])

      assert %Scan{status: "completed", found: 1, created: 1, failed: 0} = scan!()
      manga = manga_at!("[Mina Fox] Neon Tide.cbz")

      assert manga.title == "Neon Tide"
      assert manga.artists == ["mina_fox"]
      assert manga.description == "A story."
      assert manga.tags == ["female:glasses"]
      assert manga.metadata_provider == "comic_info"
      assert manga.metadata_status == nil

      assert manga.files == [
               "/uploads/%5BMina%20Fox%5D%20Neon%20Tide.cbz/01.png",
               "/uploads/%5BMina%20Fox%5D%20Neon%20Tide.cbz/02.png"
             ]

      assert %Scan{found: 1, created: 0, updated: 0} = scan!()
    end

    test "looks up the metadata of a CBZ without a ComicInfo.xml", %{library: library} do
      write_cbz!(Path.join(library, "Neon Tide.cbz"), [{"01.png", "page"}])

      scan!()

      assert %Manga{metadata_provider: "folder", metadata_status: "unavailable"} =
               manga_at!("Neon Tide.cbz")
    end

    test "makes a folder of archives an original series", %{library: library} do
      put_pages(library, "Naruto", ["cover.png"])
      write_cbz!(Path.join(library, "Naruto/Chapter 1.cbz"), [{"01.png", "page"}])
      write_cbz!(Path.join(library, "Naruto/Naruto 002.zip"), [{"01.png", "page"}])

      assert %Scan{found: 2, created: 2} = scan!()
      series = Mangas.get_original_series_by_name("Naruto")

      assert series.cover == "/uploads/Naruto/cover.png"
      assert Decimal.equal?(manga_at!("Naruto/Chapter 1.cbz").chapter_number, 1)
      assert Decimal.equal?(manga_at!("Naruto/Naruto 002.zip").chapter_number, 2)
      assert manga_at!("Naruto/Chapter 1.cbz").original_series_id == series.id
    end

    test "imports what is directly in mangas/ as mangas of their own, not chapters", %{
      library: library
    } do
      write_cbz!(Path.join(library, "mangas/Neon Tide.cbz"), [{"01.png", "page"}])
      put_pages(library, "mangas/Moon Drift", ["01.png"])
      write_cbz!(Path.join(library, "mangas/Naruto/Chapter 1.cbz"), [{"01.png", "page"}])

      assert %Scan{created: 3} = scan!()

      assert manga_at!("mangas/Neon Tide.cbz").original_series_id == nil
      assert manga_at!("mangas/Moon Drift").original_series_id == nil
      refute Mangas.get_original_series_by_name("mangas")

      assert manga_at!("mangas/Naruto/Chapter 1.cbz").original_series_id ==
               Mangas.get_original_series_by_name("Naruto").id
    end

    test "refreshes and follows an archive like a folder", %{library: library} do
      cbz = write_cbz!(Path.join(library, "Neon Tide.cbz"), [{"01.png", "page"}])
      scan!()
      manga = manga_at!("Neon Tide.cbz")

      write_cbz!(cbz, [{"01.png", "page"}, {"02.png", "page 2"}])
      assert %Scan{updated: 1} = scan!()
      assert length(manga_at!("Neon Tide.cbz").files) == 2

      File.rename!(cbz, Path.join(library, "Moon Drift.cbz"))
      assert %Scan{moved: 1, removed: 0, created: 0} = scan!()
      assert manga_at!("Moon Drift.cbz").id == manga.id
    end

    test "reports an archive it can't read and keeps its manga", %{library: library} do
      cbz = write_cbz!(Path.join(library, "Neon Tide.cbz"), [{"01.png", "page"}])
      scan!()
      File.write!(cbz, "broken")

      assert %Scan{removed: 0, errors: [%{"path" => "Neon Tide.cbz", "message" => message}]} =
               scan!()

      assert message =~ "could not read the archive"
      assert manga_at!("Neon Tide.cbz")
    end

    test "doesn't open again an archive that didn't change since the last scan", %{
      library: library
    } do
      cbz = write_cbz!(Path.join(library, "Neon Tide.cbz"), [{"01.png", "page"}])
      scan!()
      files = manga_at!("Neon Tide.cbz").files
      File.write!(cbz, "broken")
      Repo.update_all(Scan, set: [started_at: DateTime.add(DateTime.utc_now(:second), 60)])

      assert %Scan{found: 1, updated: 0, removed: 0, errors: []} = scan!()
      assert manga_at!("Neon Tide.cbz").files == files
    end

    test "opens again an archive the last scan couldn't read", %{library: library} do
      cbz = write_cbz!(Path.join(library, "Neon Tide.cbz"), [{"01.png", "page"}])
      scan!()
      File.write!(cbz, "broken")
      scan!()
      Repo.update_all(Scan, set: [started_at: DateTime.add(DateTime.utc_now(:second), 60)])

      assert %Scan{errors: [%{"path" => "Neon Tide.cbz"}]} = scan!()
    end

    test "leaves out archives without pages", %{library: library} do
      write_cbz!(Path.join(library, "Notes.zip"), [{"notes.txt", "notes"}])

      assert %Scan{found: 0, created: 0} = scan!()
    end

    @tag :pdf
    test "imports a PDF with one page per PDF page", %{library: library} do
      write_pdf!(Path.join(library, "Neon Tide.pdf"), 2)

      assert %Scan{created: 1} = scan!()

      assert manga_at!("Neon Tide.pdf").files == [
               "/uploads/Neon%20Tide.pdf/1.jpg",
               "/uploads/Neon%20Tide.pdf/2.jpg"
             ]
    end
  end

  describe "Mangas.delete_manga/1 of an archive" do
    test "deletes the archive too", %{library: library} do
      cbz = write_cbz!(Path.join(library, "Neon Tide.cbz"), [{"01.png", "page"}])
      scan!()

      {:ok, _manga} = Mangas.delete_manga(manga_at!("Neon Tide.cbz"))

      refute File.exists?(cbz)
    end
  end

  describe "due?/1" do
    test "is due without scans and once the interval passed" do
      assert LibraryScan.due?(60)

      {:ok, _scan} =
        %Scan{}
        |> Scan.changeset(%{
          status: "completed",
          started_at: DateTime.add(DateTime.utc_now(:second), -30, :minute)
        })
        |> Repo.insert()

      refute LibraryScan.due?(60)
      assert LibraryScan.due?(15)
    end
  end

  describe "Mangas.delete_manga/1" do
    test "deletes the folder of the manga too", %{library: library} do
      dir = put_pages(library, "Neon Tide", ["01.png"])
      scan!()

      {:ok, _manga} = Mangas.delete_manga(manga_at!("Neon Tide"))

      refute File.exists?(dir)
    end
  end

  describe "Library.absolute_path/1" do
    test "refuses paths that leave the library" do
      assert {:ok, path} = Library.absolute_path("Neon Tide/ch 1")
      assert String.ends_with?(path, "/Neon Tide/ch 1")
      assert Library.absolute_path("../outside") == :error
      assert Library.absolute_path("/etc") == :error
      assert Library.absolute_path("") == :error
    end
  end
end
