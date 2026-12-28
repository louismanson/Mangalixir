defmodule Mangalixir.Library do
  @moduledoc """
  The folder of the manga library, served at `/uploads`. The app keeps the
  uploads in three sections, each entry named after its title:

      series/<Series>/cover.jpg        the cover of an original series
      series/<Series>/<Chapter>/       its chapters and novels
      mangas/<Title>/                  the pages of a standalone manga
      ebooks/<Title>.epub              a standalone ebook

  Any other folder holds mangas the admin dropped there. The hidden ones are
  caches, see `Mangalixir.Library.Cache`.

  The `LIBRARY_PATH` environment variable fixes the folder. Without it, the
  settings do.
  """
  alias Mangalixir.AppSettings
  alias Mangalixir.Library.Archive
  alias Mangalixir.Library.Epub
  alias Mangalixir.MangaImports.Metadata

  @sections ~w(series mangas ebooks)

  @doc """
  The folder `LIBRARY_PATH` fixes, or nil.

  ## Examples

      iex> locked_root()
      "/library"

  """
  def locked_root, do: Application.get_env(:mangalixir, :library_path_override)

  @doc """
  True when `LIBRARY_PATH` fixes the folder.

  ## Examples

      iex> locked?()
      false

  """
  def locked?, do: locked_root() != nil

  @doc """
  The absolute path of the library folder.

  ## Examples

      iex> root()
      "/library"

  """
  def root do
    (locked_root() || AppSettings.get_settings().upload_path)
    |> Path.expand()
  end

  @doc """
  The library folder until the admin saves another one.

  ## Examples

      iex> default_root()
      "/app/priv/static/uploads"

  """
  def default_root do
    :mangalixir
    |> Application.fetch_env!(:library_path)
    |> Path.expand()
  end

  @doc """
  The absolute path of a section of the library.

  ## Examples

      iex> path("series")
      "/library/series"

  """
  def path(section) when section in @sections, do: Path.join(root(), section)

  @doc """
  The sections the app keeps in the library. Any other folder in it holds
  mangas the admin dropped there.

  ## Examples

      iex> sections()
      ["series", "mangas", "ebooks"]

  """
  def sections, do: @sections

  @doc """
  A title as the name of a folder or file of the library: without the
  characters `Plug.Static` or a Windows share refuse, and "Untitled" when
  nothing is left.

  ## Examples

      iex> folder_name("Re:Zero / Volume 1")
      "Re Zero Volume 1"

      iex> folder_name("...")
      "Untitled"

  """
  def folder_name(title) do
    title
    |> to_string()
    |> String.replace(~r/[\/\\:*?"<>|\x00-\x1f]/u, " ")
    |> String.replace(~r/\s+/u, " ")
    |> String.slice(0, 120)
    |> String.trim(" ")
    |> String.trim(".")
    |> String.trim(" ")
    |> named_or_untitled()
  end

  defp named_or_untitled(""), do: "Untitled"
  defp named_or_untitled(name), do: name

  @doc """
  The path of `name` with `extension` in `folder`, relative to the library
  root, numbered as "Name (2)" while that one is taken.

  ## Examples

      iex> free_path("mangas", "Moon Drift")
      "mangas/Moon Drift (2)"

      iex> free_path("ebooks", "Overlord 1", ".epub")
      "ebooks/Overlord 1.epub"

  """
  def free_path(folder, name, extension \\ "") do
    1
    |> Stream.iterate(&(&1 + 1))
    |> Stream.map(&numbered_path(folder, name, extension, &1))
    |> Enum.find(&(not File.exists?(Path.join(root(), &1))))
  end

  defp numbered_path(folder, name, extension, 1), do: Path.join(folder, name <> extension)

  defp numbered_path(folder, name, extension, number),
    do: Path.join(folder, "#{name} (#{number})#{extension}")

  @doc """
  The absolute path of a folder given relative to the library root. Returns
  `:error` for a path that would leave the library.

  ## Examples

      iex> absolute_path("mangas/12")
      {:ok, "/library/mangas/12"}

      iex> absolute_path("../etc")
      :error

  """
  def absolute_path(relative_path) when is_binary(relative_path) do
    relative_path
    |> Path.safe_relative()
    |> absolute_path_in(root())
  end

  defp absolute_path_in({:ok, ""}, _root), do: :error
  defp absolute_path_in({:ok, relative_path}, root), do: {:ok, Path.join(root, relative_path)}
  defp absolute_path_in(:error, _root), do: :error

  @doc """
  True for a manga kept in one file, such as a CBZ or a PDF, rather than in a
  folder of images. See `Mangalixir.Library.Archive`.

  ## Examples

      iex> archive?("Naruto/Chapter 5.cbz")
      true

      iex> archive?("Naruto/Chapter 5")
      false

  """
  def archive?(relative_path), do: Archive.archive_file?(relative_path)

  @doc """
  The name of a manga folder or archive, without the extension of an archive.

  ## Examples

      iex> source_name("Naruto/Chapter 5.cbz")
      "Chapter 5"

  """
  def source_name(relative_path) do
    relative_path
    |> Path.basename()
    |> name_without_archive_extension(archive?(relative_path))
  end

  defp name_without_archive_extension(name, true = _archive?), do: Path.rootname(name)
  defp name_without_archive_extension(name, false = _archive?), do: name

  @doc """
  The pages of a library folder or archive, in reading order: the image files
  directly inside a folder, or the pages of an archive. Returns
  `{:error, message}` for an archive the app can't read.

  ## Examples

      iex> pages("mangas/12")
      {:ok, ["001.jpg", "002.jpg"]}

      iex> pages("Broken.cbz")
      {:error, "not a readable zip file (:einval)"}

  """
  def pages(relative_path) do
    relative_path
    |> absolute_path()
    |> source_pages()
  end

  # sobelow_skip ["Traversal"]
  defp source_pages({:ok, path}) do
    path
    |> File.regular?()
    |> source_pages(archive?(path), path)
  end

  defp source_pages(:error), do: {:ok, []}

  defp source_pages(true = _file?, true = _archive?, path), do: Archive.pages(path)
  defp source_pages(_file?, _archive?, path), do: {:ok, list_page_files(path)}

  @doc """
  The pages of a library folder or archive, as `pages/1`, and none for an
  archive the app can't read.

  ## Examples

      iex> page_files("mangas/12")
      ["001.jpg", "002.jpg"]

      iex> page_files("Broken.cbz")
      []

  """
  def page_files(relative_path) do
    case pages(relative_path) do
      {:ok, page_files} -> page_files
      {:error, _message} -> []
    end
  end

  # sobelow_skip ["Traversal"]
  defp list_page_files(folder) do
    folder
    |> File.ls()
    |> page_file_names(folder)
  end

  defp page_file_names({:ok, names}, folder) do
    names
    |> Enum.filter(&(Metadata.image_file?(&1) and File.regular?(Path.join(folder, &1))))
    |> Enum.sort_by(&String.downcase/1)
  end

  defp page_file_names({:error, _reason}, _folder), do: []

  @doc """
  What the app keeps about the pages of a folder or archive: their URLs,
  their fingerprint, what they are and the cover, which is nil when the first
  page is the cover. `page_files` are the ones of `pages/1`.

  ## Examples

      iex> content("Naruto/Chapter 5", ["001.jpg"])
      %{
        files: ["/uploads/Naruto/Chapter%205/001.jpg"],
        content_signature: "9f2c1e…",
        format: "images",
        cover: nil
      }

      iex> content("Overlord/Volume 1.epub", ["OEBPS/chapter1.xhtml"])
      %{
        files: ["/uploads/Overlord/Volume%201.epub/OEBPS%2Fchapter1.xhtml"],
        content_signature: "1b2c3d…",
        format: "ebook",
        cover: "/uploads/Overlord/Volume%201.epub/cover.jpg"
      }

  """
  def content(relative_path, page_files) do
    Map.merge(
      %{
        files: page_urls(relative_path, page_files),
        content_signature: content_signature(relative_path, page_files)
      },
      archive_content(archive?(relative_path), relative_path)
    )
  end

  defp archive_content(false = _archive?, _relative_path), do: %{format: "images", cover: nil}

  defp archive_content(true = _archive?, relative_path) do
    {:ok, path} = absolute_path(relative_path)

    %{format: Archive.layout(path), cover: cover_url(relative_path, Archive.cover(path))}
  end

  defp cover_url(_relative_path, nil), do: nil
  defp cover_url(relative_path, cover), do: relative_path |> page_urls([cover]) |> hd()

  @doc """
  Opens the EPUB at a path relative to the library root, see
  `Mangalixir.Library.Epub.open/1`.

  ## Examples

      iex> open_epub("Overlord/Volume 1.epub")
      {:ok, %Epub{layout: "ebook"}}

      iex> open_epub("../etc")
      {:error, :not_epub}

  """
  def open_epub(relative_path) do
    case absolute_path(relative_path) do
      {:ok, path} -> Epub.open(path)
      :error -> {:error, :not_epub}
    end
  end

  @doc """
  The URLs the library serves the pages of a folder or archive at. The pages
  of an archive follow its own URL, as `Book.cbz/001.jpg`, and
  `MangalixirWeb.ArchivePages` serves them.

  ## Examples

      iex> page_urls("Naruto/Chapter 5.cbz", ["001.jpg"])
      ["/uploads/Naruto/Chapter%205.cbz/001.jpg"]

  """
  def page_urls(relative_path, page_files) do
    base = public_path(relative_path)

    Enum.map(page_files, &(base <> "/" <> encode_segment(&1)))
  end

  @doc """
  The file that the segments of a library URL after `/uploads` name, and its
  page when it is an archive. The inverse of `page_urls/2`.

  ## Examples

      iex> locate(["Naruto", "Chapter%205.cbz", "001.jpg"])
      {"Naruto/Chapter 5.cbz", "001.jpg"}

      iex> locate(["Naruto", "cover.jpg"])
      {"Naruto/cover.jpg", nil}

  """
  def locate(segments) do
    segments = Enum.map(segments, &URI.decode/1)

    segments
    |> Enum.drop(-1)
    |> Enum.find_index(&Archive.archive_file?/1)
    |> split_page(segments)
  end

  defp split_page(nil, segments), do: {Path.join(segments), nil}

  defp split_page(index, segments) do
    {archive, page} = Enum.split(segments, index + 1)

    {Path.join(archive), Enum.join(page, "/")}
  end

  @doc """
  The URL the library serves a folder or file at.

  ## Examples

      iex> public_path("series/One Piece")
      "/uploads/series/One%20Piece"

  """
  def public_path(relative_path) do
    relative_path
    |> Path.split()
    |> Enum.map_join("/", &encode_segment/1)
    |> then(&("/uploads/" <> &1))
  end

  defp encode_segment(segment), do: URI.encode(segment, &URI.char_unreserved?/1)

  @doc """
  True when the library can serve the files of a folder: `Plug.Static`
  refuses path segments with `:` or `\\`.

  ## Examples

      iex> servable_path?("Naruto/Chapter 5")
      true

      iex> servable_path?("Re:Zero/Chapter 1")
      false

  """
  def servable_path?(relative_path) do
    relative_path
    |> Path.split()
    |> Enum.all?(&(not String.contains?(&1, [":", "\\", "\0"])))
  end

  @doc """
  A fingerprint of the pages of a folder or archive, nil without pages. It stays
  the same after a move or rename, so the library scan can tell it from a new
  manga. `page_files` saves listing the pages again.

  ## Examples

      iex> content_signature("mangas/12")
      "9f2c1e0d5b7a4c3e8f6a1b2c3d4e5f60718293a4b5c6d7e8f9a0b1c2d3e4f506"

      iex> content_signature("mangas/empty")
      nil

  """
  def content_signature(relative_path, page_files \\ nil) do
    relative_path
    |> absolute_path()
    |> signature(page_files || page_files(relative_path))
  end

  defp signature(_folder, []), do: nil

  # sobelow_skip ["Traversal"]
  defp signature({:ok, path}, page_files) do
    path
    |> File.regular?()
    |> signature_text(path, page_files)
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp signature(:error, _page_files), do: nil

  defp signature_text(true = _file?, archive, page_files),
    do: Enum.join(page_files, "\n") <> "\n" <> to_string(file_size(archive))

  # sobelow_skip ["Traversal"]
  defp signature_text(false = _file?, folder, page_files),
    do: Enum.map_join(page_files, "\n", &"#{&1}:#{file_size(Path.join(folder, &1))}")

  defp file_size(path) do
    case File.stat(path) do
      {:ok, %File.Stat{size: size}} -> size
      {:error, _reason} -> 0
    end
  end

  @doc """
  True when the file at `relative_path` was last written, moved or replaced
  before `datetime`.

  ## Examples

      iex> unchanged_since?("Naruto/Chapter 5.cbz", ~U[2026-12-01 10:00:00Z])
      true

  """
  def unchanged_since?(relative_path, datetime) do
    relative_path
    |> absolute_path()
    |> changed_before?(DateTime.to_unix(datetime))
  end

  # sobelow_skip ["Traversal"]
  defp changed_before?({:ok, path}, seconds) do
    case File.stat(path, time: :posix) do
      {:ok, %File.Stat{mtime: mtime, ctime: ctime}} -> max(mtime, ctime) < seconds
      {:error, _reason} -> false
    end
  end

  defp changed_before?(:error, _seconds), do: false

  @doc """
  Deletes a folder or archive of the library, given relative to the library
  root. A manga without pages has none to delete.

  ## Examples

      iex> remove_folder("mangas/12")
      :ok

      iex> remove_folder(nil)
      :ok

      iex> remove_folder("../etc")
      {:error, :invalid_path}

  """
  def remove_folder(nil), do: :ok

  # sobelow_skip ["Traversal"]
  def remove_folder(relative_path) do
    case absolute_path(relative_path) do
      {:ok, folder} -> remove_existing_folder(folder)
      :error -> {:error, :invalid_path}
    end
  end

  # sobelow_skip ["Traversal"]
  defp remove_existing_folder(folder) do
    case File.rm_rf(folder) do
      {:ok, _removed} -> :ok
      {:error, reason, _file} -> {:error, reason}
    end
  end

  @doc """
  Moves a folder or file of the library to another path of it, both relative
  to the library root. It refuses a target that is taken.

  ## Examples

      iex> move_entry("mangas/12", "mangas/Moon Drift")
      :ok

      iex> move_entry("series/Naruto", "series/Bleach")
      {:error, :eexist}

  """
  def move_entry(from, to) do
    with {:ok, source} <- absolute_path(from),
         {:ok, target} <- absolute_path(to) do
      move_free_entry({File.exists?(source), File.exists?(target)}, source, target)
    else
      :error -> {:error, :invalid_path}
    end
  end

  defp move_free_entry({false, _target_exists?}, _source, _target), do: {:error, :enoent}
  defp move_free_entry({true, true}, _source, _target), do: {:error, :eexist}

  # sobelow_skip ["Traversal"]
  defp move_free_entry({true, false}, source, target) do
    File.mkdir_p!(Path.dirname(target))
    move_folder(source, target)
  end

  @doc """
  Checks the app can keep the library in `path`.

  ## Examples

      iex> check_folder("/library")
      :ok

      iex> check_folder("library")
      {:error, "must be an absolute path"}

  """
  def check_folder(path) do
    path
    |> Path.type()
    |> check_folder(File.stat(path))
  end

  defp check_folder(:absolute, {:ok, %File.Stat{type: :directory, access: :read_write}}),
    do: :ok

  defp check_folder(:absolute, {:ok, %File.Stat{type: :directory}}),
    do: {:error, "must be a folder the app can write to"}

  defp check_folder(:absolute, _stat), do: {:error, "must be an existing folder"}
  defp check_folder(_type, _stat), do: {:error, "must be an absolute path"}

  @doc """
  Moves every entry of the library from one folder to another. It refuses a
  folder that already holds a library, so manga folders with the same id
  don't mix, and puts back what it moved when a folder fails halfway.

  ## Examples

      iex> move("/library", "/mnt/library")
      :ok

      iex> move("/library", "/mnt/taken")
      {:error, "already holds a library"}

  """
  def move(from, to), do: move_library(Path.expand(from), Path.expand(to))

  defp move_library(root, root), do: :ok

  defp move_library(from, to) do
    sections = library_entries(File.ls(from))

    case Enum.any?(sections, &taken?(Path.join(to, &1))) do
      true -> {:error, "already holds a library"}
      false -> move_sections(sections, from, to)
    end
  end

  defp library_entries({:ok, entries}), do: Enum.sort(entries)
  defp library_entries({:error, _reason}), do: []

  defp taken?(folder), do: File.exists?(folder) and File.ls(folder) != {:ok, []}

  defp move_sections(sections, from, to) do
    case Enum.split_while(sections, &(move_folder(Path.join(from, &1), Path.join(to, &1)) == :ok)) do
      {_moved, []} ->
        :ok

      {moved, _failed} ->
        Enum.each(moved, &move_folder(Path.join(to, &1), Path.join(from, &1)))
        {:error, "could not move the library"}
    end
  end

  # sobelow_skip ["Traversal"]
  defp move_folder(source, target) do
    case File.rename(source, target) do
      {:error, :exdev} -> copy_folder(source, target)
      result -> result
    end
  end

  # sobelow_skip ["Traversal"]
  defp copy_folder(source, target) do
    case File.cp_r(source, target) do
      {:ok, _files} ->
        File.rm_rf(source)
        :ok

      {:error, reason, _file} ->
        File.rm_rf(target)
        {:error, reason}
    end
  end
end
