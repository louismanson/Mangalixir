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

  defp move_library(from, to) do
    sections = Enum.filter(@sections, &File.dir?(Path.join(from, &1)))

    case Enum.any?(sections, &taken?(Path.join(to, &1))) do
      true -> {:error, "already holds a library"}
      false -> move_sections(sections, from, to)
    end
  end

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
