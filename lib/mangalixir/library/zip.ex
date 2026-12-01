defmodule Mangalixir.Library.Zip do
  @moduledoc """
  Lists and reads the entries of a zip file in memory. Nothing is extracted
  to disk, so the names inside a zip can't write anywhere.
  """

  require Record

  Record.defrecordp(:zip_file, Record.extract(:zip_file, from_lib: "stdlib/include/zip.hrl"))

  @doc """
  The sizes of the files inside the zip at the absolute `path`, by name.

  ## Examples

      iex> entries("/library/Book.cbz")
      {:ok, %{"001.jpg" => 48_213, "ComicInfo.xml" => 310}}

      iex> entries("/library/broken.cbz")
      {:error, "not a readable zip file (:einval)"}

  """
  # sobelow_skip ["Traversal"]
  def entries(path) do
    path
    |> String.to_charlist()
    |> :zip.list_dir()
    |> entry_sizes()
  end

  defp entry_sizes({:ok, records}) do
    records
    |> Enum.flat_map(&zip_entry/1)
    |> Map.new()
    |> then(&{:ok, &1})
  end

  defp entry_sizes({:error, reason}), do: {:error, "not a readable zip file (#{inspect(reason)})"}

  defp zip_entry(zip_file(name: name, info: info)),
    do: zip_entry(name, File.Stat.from_record(info))

  defp zip_entry(_comment), do: []

  defp zip_entry(name, %File.Stat{type: :regular, size: size}),
    do: [{List.to_string(name), size}]

  defp zip_entry(_name, %File.Stat{}), do: []

  @doc """
  The contents of one entry of the zip at the absolute `path`.

  ## Examples

      iex> read("/library/Book.cbz", "001.jpg")
      {:ok, <<255, 216, 255, ...>>}

      iex> read("/library/Book.cbz", "missing.jpg")
      {:error, :not_found}

  """
  def read(path, name) do
    case read_many(path, [name]) do
      {:ok, %{^name => binary}} -> {:ok, binary}
      {:ok, _missing} -> {:error, :not_found}
      error -> error
    end
  end

  @doc """
  The contents of several entries of the zip at the absolute `path`, by name,
  opening it once. The entries that are not there are left out.

  ## Examples

      iex> read_many("/library/Book.epub", ["mimetype", "missing.opf"])
      {:ok, %{"mimetype" => "application/epub+zip"}}

  """
  # sobelow_skip ["Traversal"]
  def read_many(path, names) do
    path
    |> String.to_charlist()
    |> :zip.extract([:memory, {:file_list, Enum.map(names, &String.to_charlist/1)}])
    |> extracted()
  end

  defp extracted({:ok, files}),
    do: {:ok, Map.new(files, fn {name, binary} -> {List.to_string(name), binary} end)}

  defp extracted({:error, reason}), do: {:error, reason}
end
