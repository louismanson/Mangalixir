defmodule Mangalixir.Library do
  @moduledoc """
  The folder that holds the manga library: the pages of each manga under
  `mangas/` and the original series covers under `series/`. It is served at
  `/uploads`, so the paths saved in the database don't depend on where it is.

  The `LIBRARY_PATH` environment variable fixes the folder, as a docker-compose
  does for the volume it mounts. Without it, the folder is the upload path of
  the settings.
  """
  alias Mangalixir.AppSettings
  alias Mangalixir.Library.Archive
  alias Mangalixir.MangaImports.Metadata

  @sections ~w(mangas series)

  def locked_root, do: Application.get_env(:mangalixir, :library_path_override)

  def locked?, do: locked_root() != nil

  def root do
    (locked_root() || AppSettings.get_settings().upload_path)
    |> Path.expand()
  end

  @doc """
  The library folder until the admin saves another one.
  """
  def default_root do
    :mangalixir
    |> Application.fetch_env!(:library_path)
    |> Path.expand()
  end

  def path(section) when section in @sections, do: Path.join(root(), section)

  @doc """
  The sections the app keeps in the library. Any other folder in it holds
  mangas the admin dropped there.
  """
  def sections, do: @sections

  @doc """
  The absolute path of a folder given relative to the library root. Returns
  `:error` for a path that would leave the library.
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
  """
  def archive?(relative_path), do: Archive.archive_file?(relative_path)

  @doc """
  The name of a manga folder or archive, without the extension of an archive:
  `Chapter 5` for `Naruto/Chapter 5.cbz`.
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
  The URLs the library serves the pages of a folder or archive at. The pages
  of an archive follow its own URL, as `Book.cbz/001.jpg`, and
  `MangalixirWeb.ArchivePages` serves them.
  """
  def page_urls(relative_path, page_files) do
    base = public_path(relative_path)

    Enum.map(page_files, &(base <> "/" <> encode_segment(&1)))
  end

  defp public_path(relative_path) do
    relative_path
    |> Path.split()
    |> Enum.map_join("/", &encode_segment/1)
    |> then(&("/uploads/" <> &1))
  end

  defp encode_segment(segment), do: URI.encode(segment, &URI.char_unreserved?/1)

  @doc """
  True when the library can serve the files of a folder: `Plug.Static`
  refuses path segments with `:` or `\\`.
  """
  def servable_path?(relative_path) do
    relative_path
    |> Path.split()
    |> Enum.all?(&(not String.contains?(&1, [":", "\\", "\0"])))
  end

  @doc """
  A fingerprint of the pages of a folder or archive, made of the name and size
  of each one. A folder that was moved or renamed keeps it, so the library scan can
  tell it apart from a new manga. It is nil for a folder without pages.
  `page_files` saves listing the folder again when the caller has them.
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

  # The pages of an archive have no size of their own: its fingerprint is
  # their names and the size of the archive.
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
  Deletes a folder or archive of the library, given relative to the library
  root.
  """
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
  Checks the app can keep the library in `path`.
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
  Moves the library from one folder to another. It refuses a folder that
  already holds a library, so manga folders with the same id don't mix, and
  puts back what it moved when a folder fails halfway.
  """
  def move(from, to), do: move_library(Path.expand(from), Path.expand(to))

  defp move_library(root, root), do: :ok

  # Besides its sections, the library holds the manga folders the admin
  # dropped in it, so every entry moves.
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
      # Another volume, such as an external drive, can't take a rename.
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
