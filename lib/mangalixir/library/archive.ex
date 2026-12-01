defmodule Mangalixir.Library.Archive do
  @moduledoc """
  A manga kept in one file instead of a folder of images: a CBZ or ZIP, whose
  pages are the images inside it, a PDF, whose pages the app renders as images
  with `Mangalixir.Library.Pdf`, or an EPUB, read with
  `Mangalixir.Library.Epub`.

  The pages of an archive are named like files, so the library serves them
  at the URL of the archive followed by the page: `Book.cbz/001.jpg`, or
  `Book.pdf/1.jpg` for the first page of a PDF. The pages of an EPUB of text
  are its documents, which are never served: the reader shows them.
  """

  alias Mangalixir.Library.Epub
  alias Mangalixir.Library.Pdf
  alias Mangalixir.Library.Zip
  alias Mangalixir.MangaImports.Metadata

  @zip_extensions ~w(.cbz .zip)
  @pdf_extensions ~w(.pdf)
  @epub_extensions ~w(.epub)

  @doc """
  The file extensions of the archives the app reads.

  ## Examples

      iex> extensions()
      [".cbz", ".zip", ".pdf", ".epub"]

  """
  def extensions, do: @zip_extensions ++ @pdf_extensions ++ @epub_extensions

  @doc """
  The format of an archive after its file name: `:zip`, `:pdf`, `:epub`, or
  nil for a file that is not an archive.

  ## Examples

      iex> format("Book.CBZ")
      :zip

      iex> format("Book.pdf")
      :pdf

      iex> format("Book.epub")
      :epub

      iex> format("cover.jpg")
      nil

  """
  def format(name) when is_binary(name) do
    name
    |> Path.extname()
    |> String.downcase()
    |> extension_format()
  end

  defp extension_format(extension) when extension in @zip_extensions, do: :zip
  defp extension_format(extension) when extension in @pdf_extensions, do: :pdf
  defp extension_format(extension) when extension in @epub_extensions, do: :epub
  defp extension_format(_extension), do: nil

  @doc """
  True for a file name with the extension of an archive.

  ## Examples

      iex> archive_file?("Book.cbz")
      true

      iex> archive_file?("cover.jpg")
      false

  """
  def archive_file?(name) when is_binary(name), do: format(name) != nil
  def archive_file?(_name), do: false

  @doc """
  The pages of the archive at the absolute `path`, in reading order. Returns
  `{:error, message}` when the archive can't be read. Hidden files and the
  `__MACOSX` folder of a ZIP are no pages.

  ## Examples

      iex> pages("/library/Book.cbz")
      {:ok, ["001.jpg", "002.jpg"]}

      iex> pages("/library/Book.pdf")
      {:ok, ["1.jpg", "2.jpg"]}

  """
  def pages(path), do: pages(format(path), path)

  defp pages(:zip, path), do: zip_pages(path)
  defp pages(:pdf, path), do: Pdf.pages(path)

  defp pages(:epub, path) do
    case Epub.open(path) do
      {:ok, epub} -> {:ok, Epub.pages(epub)}
      {:error, reason} -> {:error, Epub.error_message(reason)}
    end
  end

  @doc """
  What the pages of the archive at the absolute `path` are: `"ebook"` for the
  documents of an EPUB of text, else `"images"`.

  ## Examples

      iex> layout("/library/Novel.epub")
      "ebook"

      iex> layout("/library/Book.cbz")
      "images"

  """
  def layout(path), do: layout(format(path), path)

  defp layout(:epub, path) do
    case Epub.open(path) do
      {:ok, epub} -> epub.layout
      {:error, _reason} -> "images"
    end
  end

  defp layout(_format, _path), do: "images"

  @doc """
  The name of the cover of the archive at the absolute `path`, or nil when
  its first page is the cover. Only the EPUBs of text have one.

  ## Examples

      iex> cover("/library/Novel.epub")
      "OEBPS/Images/cover.jpg"

      iex> cover("/library/Book.cbz")
      nil

  """
  def cover(path), do: cover(format(path), path)

  defp cover(:epub, path) do
    case Epub.open(path) do
      {:ok, %Epub{layout: "ebook"} = epub} -> Epub.cover(epub)
      _images_or_error -> nil
    end
  end

  defp cover(_format, _path), do: nil

  @doc """
  The contents of one image of the archive at the absolute `path`, as
  `{:ok, binary}`: a page, or an illustration of an EPUB.

  ## Examples

      iex> read_page("/library/Book.cbz", "001.jpg")
      {:ok, <<255, 216, 255, ...>>}

      iex> read_page("/library/Book.cbz", "notes.txt")
      {:error, :not_found}

  """
  def read_page(path, page) when is_binary(page), do: read_page(format(path), path, page)

  defp read_page(:zip, path, page), do: read_image(path, page, Metadata.image_file?(page))
  defp read_page(:epub, path, page), do: read_image(path, page, Metadata.image_file?(page))
  defp read_page(:pdf, path, page), do: Pdf.render_page(path, page)

  @doc """
  The text of the `ComicInfo.xml` inside the archive at the absolute `path`,
  or nil when it has none.

  ## Examples

      iex> comic_info("/library/Book.cbz")
      "<ComicInfo><Title>Book</Title></ComicInfo>"

      iex> comic_info("/library/Book.pdf")
      nil

  """
  def comic_info(path), do: comic_info(format(path), path)

  defp comic_info(:zip, path) do
    path
    |> Zip.entries()
    |> comic_info_entry()
    |> read_comic_info(path)
  end

  defp comic_info(_format, _path), do: nil

  defp comic_info_entry({:ok, entries}) do
    entries
    |> Map.keys()
    |> Enum.filter(&(&1 |> Path.basename() |> String.downcase() == "comicinfo.xml"))
    |> Enum.min_by(&length(Path.split(&1)), fn -> nil end)
  end

  defp comic_info_entry({:error, _message}), do: nil

  defp read_comic_info(nil, _path), do: nil

  defp read_comic_info(entry, path) do
    case Zip.read(path, entry) do
      {:ok, text} -> text
      {:error, _reason} -> nil
    end
  end

  defp zip_pages(path) do
    with {:ok, entries} <- Zip.entries(path) do
      entries
      |> Map.keys()
      |> Enum.filter(&zip_page?/1)
      |> Enum.sort_by(&String.downcase/1)
      |> then(&{:ok, &1})
    end
  end

  defp zip_page?(entry) do
    Metadata.image_file?(entry) and
      not String.starts_with?(entry, "__MACOSX/") and
      not String.starts_with?(Path.basename(entry), ".")
  end

  defp read_image(_path, _page, false = _image?), do: {:error, :not_found}
  defp read_image(path, page, true = _image?), do: Zip.read(path, page)
end
