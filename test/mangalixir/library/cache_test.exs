defmodule Mangalixir.Library.CacheTest do
  use Mangalixir.DataCase

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.AppSettings
  alias Mangalixir.Library.Archive
  alias Mangalixir.Library.Cache
  alias Mangalixir.Library.Thumbnail
  alias Mangalixir.Mangas
  alias Vix.Vips.Image
  alias Vix.Vips.Operation

  setup do
    library_dir =
      System.tmp_dir!()
      |> Path.join("mangalixir-cache-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library_dir)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    {:ok, black} = Operation.black(600, 900)
    {:ok, jpeg} = Image.write_to_buffer(black, ".jpg")

    %{library: library_dir, jpeg: jpeg}
  end

  defp cached(library, cache \\ ".thumbs"),
    do: library |> Path.join(cache) |> Path.join("**/*@*") |> Path.wildcard()

  test "prune removes what is kept of a gone or changed source", %{
    library: library,
    jpeg: jpeg
  } do
    kept = write_cbz!(Path.join(library, "Kept/Chapter 1.cbz"), [{"01.jpg", jpeg}])
    gone = write_cbz!(Path.join(library, "Gone/Chapter 1.cbz"), [{"01.jpg", jpeg}])
    File.write!(Path.join(library, "Kept/cover.webp"), jpeg)

    assert {:ok, _webp, old_stamp} = Thumbnail.fetch("Kept/Chapter 1.cbz", "01.jpg")
    assert {:ok, _webp, _stamp} = Thumbnail.fetch("Gone/Chapter 1.cbz", "01.jpg")
    assert {:ok, _webp, cover_stamp} = Thumbnail.fetch("Kept/cover.webp", nil)

    File.rm!(gone)
    write_cbz!(kept, [{"01.jpg", jpeg}, {"02.jpg", jpeg}])
    File.touch!(kept, System.os_time(:second) + 10)
    assert {:ok, _webp, new_stamp} = Thumbnail.fetch("Kept/Chapter 1.cbz", "01.jpg")
    assert new_stamp != old_stamp
    assert length(cached(library)) == 4

    assert Cache.prune() == :ok

    assert library |> cached() |> Enum.map(&Path.basename/1) |> Enum.sort() ==
             Enum.sort(["01.jpg@#{new_stamp}.webp", "image@#{cover_stamp}.webp"])
  end

  test "purge removes what is kept under a path", %{library: library, jpeg: jpeg} do
    write_cbz!(Path.join(library, "Series/Chapter 1.cbz"), [{"01.jpg", jpeg}])
    File.write!(Path.join(library, "Other.jpg"), jpeg)

    assert {:ok, _webp, _stamp} = Thumbnail.fetch("Series/Chapter 1.cbz", "01.jpg")
    assert {:ok, _webp, _stamp} = Thumbnail.fetch("Other.jpg", nil)

    assert Cache.purge("Series") == :ok
    assert Cache.purge("") == :ok
    assert Cache.purge("../outside") == :ok
    assert Cache.purge(nil) == :ok

    assert [file] = cached(library)
    assert file =~ "Other.jpg"
  end

  test "keeps the thumbnails in the library, out of their own reach", %{
    library: library,
    jpeg: jpeg
  } do
    File.write!(Path.join(library, "cover.jpg"), jpeg)

    assert {:ok, _webp, _stamp} = Thumbnail.fetch("cover.jpg", nil)
    assert [file] = cached(library)
    assert Thumbnail.fetch(Path.relative_to(file, library), nil) == {:error, :not_found}
  end

  test "ensure makes the missing thumbnails only", %{library: library, jpeg: jpeg} do
    write_cbz!(Path.join(library, "Book.cbz"), [{"01.jpg", jpeg}, {"02.jpg", jpeg}])
    assert {:ok, _webp, _stamp} = Thumbnail.fetch("Book.cbz", "01.jpg")
    [kept] = cached(library)
    File.write!(kept, "kept")

    assert Thumbnail.ensure([
             "/uploads/Book.cbz/01.jpg",
             "/uploads/Book.cbz/02.jpg",
             "/uploads/missing.jpg",
             "https://example.com/uploads/a.jpg",
             nil
           ]) == :ok

    assert length(cached(library)) == 2
    assert File.read!(kept) == "kept"
  end

  test "makes the thumbnails of new pages when the settings ask for it", %{
    library: library,
    jpeg: jpeg
  } do
    File.write!(Path.join(library, "01.jpg"), jpeg)
    attrs = %{title: "Dawn Runner", type: "manga", files: ["/uploads/01.jpg"]}

    assert {:ok, _manga} = Mangas.create_manga(attrs)
    assert cached(library) == []

    {:ok, _settings} = AppSettings.update_settings(%{pregenerate_thumbnails: true})

    assert {:ok, manga} = Mangas.create_manga(attrs)
    assert [_thumbnail] = cached(library)

    File.write!(Path.join(library, "02.jpg"), jpeg)
    assert {:ok, _manga} = Mangas.update_manga(manga, %{files: ["/uploads/02.jpg"]})
    assert length(cached(library)) == 2
  end

  @tag :pdf
  test "keeps the PDF pages in the library and purges them with their manga", %{
    library: library
  } do
    pdf = write_pdf!(Path.join(library, "Series/Book.pdf"), 2)

    assert {:ok, _jpeg} = Archive.read_page(pdf, "2.jpg")
    assert [page] = cached(library, ".pages")
    assert page =~ Path.join([library, ".pages", "Series/Book.pdf", "2@"])

    assert Cache.purge("Series") == :ok
    assert cached(library, ".pages") == []
  end
end
