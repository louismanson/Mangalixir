defmodule Mangalixir.Library.Cache do
  @moduledoc """
  The caches the app keeps in the library folder, so they live in its volume
  and move with it: the thumbnails in `.thumbs/`, see
  `Mangalixir.Library.Thumbnail`, and the rendered PDF pages in `.pages/`,
  see `Mangalixir.Library.Pdf`. The library scan skips them, as every hidden
  entry.

  Each mirrors the library, with a folder per source file, and names what it
  keeps `<name>@<stamp>.<extension>`, the stamp being the size and date of the
  source when it was made. A source that changes gets new files; the old ones,
  and those of the mangas that are gone, are removed by `purge/1` and
  `prune/0`. Removing a cache folder is safe: it is made again.
  """

  alias Mangalixir.Library
  alias Mangalixir.Library.Pdf
  alias Mangalixir.Library.Thumbnail

  @doc """
  The stamp of the source file at the absolute `path`: its size and date.

  ## Examples

      iex> stamp("/library/Naruto/Chapter 5.cbz")
      {:ok, "1048576-1765123456"}

      iex> stamp("/library/Naruto")
      {:error, :not_found}

  """
  # sobelow_skip ["Traversal"]
  def stamp(path) do
    case File.stat(path, time: :posix) do
      {:ok, %File.Stat{type: :regular, size: size, mtime: mtime}} -> {:ok, "#{size}-#{mtime}"}
      _missing_or_folder -> {:error, :not_found}
    end
  end

  @doc """
  The contents of the cache `file`, made with `make` when it isn't there yet
  and kept. It is written whole or not at all, so a file being made is never
  read half done; one that can't be written is made again next time.

  ## Examples

      iex> fetch("/library/.thumbs/Book.cbz/001.jpg@1048576-1765123456.webp", fn -> {:ok, "webp"} end)
      {:ok, "webp"}

  """
  # sobelow_skip ["Traversal"]
  def fetch(file, make) do
    case File.read(file) do
      {:ok, binary} -> {:ok, binary}
      {:error, _reason} -> keep(make.(), file)
    end
  end

  @doc """
  Makes the cache `file` with `make`, as `fetch/2` does, unless it is there
  already, which it doesn't read.

  ## Examples

      iex> ensure("/library/.thumbs/Book.cbz/001.jpg@1048576-1765123456.webp", fn -> {:ok, "webp"} end)
      :ok

  """
  def ensure(file, make) do
    case File.exists?(file) do
      true -> :ok
      false -> make.() |> keep(file) |> made()
    end
  end

  defp made({:ok, _binary}), do: :ok
  defp made(error), do: error

  # sobelow_skip ["Traversal"]
  defp keep({:ok, binary} = made, file) do
    partial = "#{file}.#{System.unique_integer([:positive])}.part"

    with :ok <- File.mkdir_p(Path.dirname(file)),
         :ok <- File.write(partial, binary) do
      File.rename(partial, file)
    end

    made
  end

  defp keep(error, _file), do: error

  @doc """
  Removes what the caches keep of everything at `relative_path` in the
  library: a manga that is deleted or moved.

  ## Examples

      iex> purge("Naruto/Chapter 5.cbz")
      :ok

  """
  def purge(nil), do: :ok

  def purge(relative_path) do
    root = Library.root()

    relative_path
    |> Path.safe_relative()
    |> remove(caches(root))
  end

  defp remove({:ok, ""}, _caches), do: :ok

  # sobelow_skip ["Traversal"]
  defp remove({:ok, relative_path}, caches),
    do: Enum.each(caches, &(&1 |> Path.join(relative_path) |> File.rm_rf()))

  defp remove(:error, _caches), do: :ok

  @doc """
  Removes what the caches keep of sources that are gone or changed: the
  mangas deleted or renamed out of the app, which a library scan finds.

  ## Examples

      iex> prune()
      :ok

  """
  def prune do
    root = Library.root()

    root
    |> caches()
    |> Enum.each(&prune_cache(&1, root))
  end

  defp caches(root), do: [Thumbnail.cache_root(root), Pdf.cache_root(root)]

  defp prune_cache(cache, root) do
    cache
    |> Path.join("**/*")
    |> Path.wildcard(match_dot: true)
    |> Enum.filter(&File.regular?/1)
    |> Enum.group_by(&Path.dirname/1)
    |> Enum.each(fn {folder, files} -> prune_folder(folder, files, cache, root) end)
  end

  defp prune_folder(folder, files, cache, root) do
    root
    |> Path.join(Path.relative_to(folder, cache))
    |> stamp()
    |> prune_files(folder, files)
  end

  # sobelow_skip ["Traversal"]
  defp prune_files({:ok, stamp}, _folder, files) do
    files
    |> Enum.reject(&(&1 |> Path.rootname() |> String.ends_with?("@" <> stamp)))
    |> Enum.each(&File.rm/1)
  end

  # sobelow_skip ["Traversal"]
  defp prune_files({:error, :not_found}, folder, _files), do: File.rm_rf(folder)
end
