defmodule Mangalixir.Library.ArchiveTest do
  use Mangalixir.DataCase

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.Library.Archive

  setup {Mangalixir.LibraryFixtures, :tmp_library}

  describe "format/1" do
    test "tells archives apart by their extension" do
      assert Archive.format("Book.cbz") == :zip
      assert Archive.format("Book.ZIP") == :zip
      assert Archive.format("Book.pdf") == :pdf
      assert Archive.format("01.png") == nil
      refute Archive.archive_file?("Neon Tide")
    end
  end

  describe "a CBZ" do
    test "has the images inside it as pages, in order", %{library: library} do
      cbz =
        write_cbz!(Path.join(library, "Book.cbz"), [
          {"02.png", "page 2"},
          {"01.png", "page 1"},
          {"ComicInfo.xml", "<ComicInfo/>"},
          {"__MACOSX/._01.png", "junk"},
          {".hidden.png", "junk"},
          {"extra/03.jpg", "page 3"}
        ])

      assert Archive.pages(cbz) == {:ok, ["01.png", "02.png", "extra/03.jpg"]}
      assert Archive.read_page(cbz, "extra/03.jpg") == {:ok, "page 3"}
      assert Archive.read_page(cbz, "04.png") == {:error, :not_found}
      assert Archive.read_page(cbz, "ComicInfo.xml") == {:error, :not_found}
      assert Archive.comic_info(cbz) == "<ComicInfo/>"
    end

    test "has no ComicInfo when it holds none", %{library: library} do
      cbz = write_cbz!(Path.join(library, "Book.cbz"), [{"01.png", "page"}])

      assert Archive.comic_info(cbz) == nil
    end

    test "can't be read when it is not a zip", %{library: library} do
      cbz = Path.join(library, "Broken.cbz")
      File.write!(cbz, "not a zip")

      assert {:error, "not a readable zip file" <> _reason} = Archive.pages(cbz)
    end
  end

  describe "a PDF" do
    @describetag :pdf

    test "has one page per PDF page, rendered as a JPEG and cached", %{library: library} do
      pdf = write_pdf!(Path.join(library, "Book.pdf"), 3)

      assert Archive.pages(pdf) == {:ok, ["1.jpg", "2.jpg", "3.jpg"]}
      assert {:ok, <<0xFF, 0xD8, _rest::binary>> = jpeg} = Archive.read_page(pdf, "2.jpg")
      assert [_one_cached_page] = Path.wildcard(Path.join(library, ".pages/Book.pdf/2@*.jpg"))
      assert Archive.read_page(pdf, "2.jpg") == {:ok, jpeg}
    end

    test "has no pages out of its range", %{library: library} do
      pdf = write_pdf!(Path.join(library, "Book.pdf"), 1)

      assert Archive.read_page(pdf, "2.jpg") == {:error, :not_found}
      assert Archive.read_page(pdf, "0.jpg") == {:error, :not_found}
      assert Archive.read_page(pdf, "cover.png") == {:error, :not_found}
    end

    test "can't be read when it is not a PDF", %{library: library} do
      pdf = Path.join(library, "Broken.pdf")
      File.write!(pdf, "not a pdf")

      assert {:error, "not a readable PDF" <> _reason} = Archive.pages(pdf)
    end
  end
end
