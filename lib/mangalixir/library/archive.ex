defmodule Mangalixir.Library.Archive do
  @moduledoc """
  A manga kept in one file instead of a folder of images: a CBZ or ZIP, whose
  pages are the images inside it, or a PDF, whose pages the app renders as
  images with `Mangalixir.Library.Pdf`.

  The pages of an archive are named like files, so the library serves them
  at the URL of the archive followed by the page: `Book.cbz/001.jpg`, or
  `Book.pdf/1.jpg` for the first page of a PDF.
  """

  require Record

  alias Mangalixir.Library.Pdf
  alias Mangalixir.MangaImports.Metadata

  Record.defrecordp(:zip_file, Record.extract(:zip_file, from_lib: "stdlib/include/zip.hrl"))

  @zip_extensions ~w(.cbz .zip)
  @pdf_extensions ~w(.pdf)

  @doc """
  The file extensions of the archives the app reads.

  ## Examples

      iex> extensions()
      [".cbz", ".zip", ".pdf"]

  """
  def extensions, do: @zip_extensions ++ @pdf_extensions

  @doc """
  The format of an archive after its file name: `:zip`, `:pdf`, or nil for a
  file that is not an archive.

  ## Examples

      iex> format("Book.CBZ")
      :zip

      iex> format("Book.pdf")
      :pdf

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

  @doc """
  The contents of one page of the archive at the absolute `path`, as
  `{:ok, binary}`.

  ## Examples

      iex> read_page("/library/Book.cbz", "001.jpg")
      {:ok, <<255, 216, 255, ...>>}

      iex> read_page("/library/Book.cbz", "notes.txt")
      {:error, :not_found}

  """
  def read_page(path, page) when is_binary(page), do: read_page(format(path), path, page)

  defp read_page(:zip, path, page), do: read_zip_page(path, page, Metadata.image_file?(page))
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
    |> zip_entries()
    |> comic_info_entry()
    |> read_comic_info(path)
  end

  defp comic_info(:pdf, _path), do: nil

  defp comic_info_entry({:ok, entries}) do
    entries
    |> Enum.filter(&(&1 |> Path.basename() |> String.downcase() == "comicinfo.xml"))
    |> Enum.min_by(&length(Path.split(&1)), fn -> nil end)
  end

  defp comic_info_entry({:error, _message}), do: nil

  defp read_comic_info(nil, _path), do: nil

  defp read_comic_info(entry, path) do
    case extract_entry(path, entry) do
      {:ok, text} -> text
      {:error, _reason} -> nil
    end
  end

  defp zip_pages(path) do
    case zip_entries(path) do
      {:ok, entries} ->
        {:ok, entries |> Enum.filter(&zip_page?/1) |> Enum.sort_by(&String.downcase/1)}

      error ->
        error
    end
  end

  defp zip_page?(entry) do
    Metadata.image_file?(entry) and
      not String.starts_with?(entry, "__MACOSX/") and
      not String.starts_with?(Path.basename(entry), ".")
  end

  # sobelow_skip ["Traversal"]
  defp zip_entries(path) do
    path
    |> String.to_charlist()
    |> :zip.list_dir()
    |> zip_entry_names()
  end

  defp zip_entry_names({:ok, records}) do
    records
    |> Enum.flat_map(&zip_file_name/1)
    |> then(&{:ok, &1})
  end

  defp zip_entry_names({:error, reason}),
    do: {:error, "not a readable zip file (#{inspect(reason)})"}

  defp zip_file_name(zip_file(name: name, info: info)),
    do: zip_file_name(name, File.Stat.from_record(info))

  defp zip_file_name(_comment), do: []

  defp zip_file_name(name, %File.Stat{type: :regular}), do: [List.to_string(name)]
  defp zip_file_name(_name, %File.Stat{}), do: []

  defp read_zip_page(_path, _page, false = _image?), do: {:error, :not_found}
  defp read_zip_page(path, page, true = _image?), do: extract_entry(path, page)

  # sobelow_skip ["Traversal"]
  defp extract_entry(path, entry) do
    path
    |> String.to_charlist()
    |> :zip.extract([:memory, {:file_list, [String.to_charlist(entry)]}])
    |> extracted_entry()
  end

  defp extracted_entry({:ok, [{_name, binary}]}), do: {:ok, binary}
  defp extracted_entry({:ok, []}), do: {:error, :not_found}
  defp extracted_entry({:error, reason}), do: {:error, reason}
end
