defmodule Mangalixir.LibraryLayout do
  @moduledoc """
  Moves the uploads of a library from the layout of v0.1, named after ids,
  to the one of `Mangalixir.Library`, named after titles:

      mangas/12/              → mangas/<Title>/ or series/<Series>/<Title>/
      mangas/12.epub          → ebooks/<Title>.epub or series/<Series>/<Title>.epub
      series/<uuid>.jpg       → series/<Series>/cover.jpg

  The database follows each move. Running it again moves nothing, so the
  release runs it on every start.
  """

  import Ecto.Query, warn: false

  alias Mangalixir.Library
  alias Mangalixir.MangaImports
  alias Mangalixir.Mangas.CoverUploads
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.Repo

  @doc """
  Moves the mangas and series covers still in the old layout and returns how
  many of each it moved.

  ## Examples

      iex> migrate()
      %{mangas: 12, covers: 3}

  """
  def migrate do
    %{
      mangas: legacy_mangas() |> Enum.count(&(move_manga(&1) == :ok)),
      covers: legacy_covers() |> Enum.count(&(move_cover(&1) == :ok))
    }
  end

  defp legacy_mangas do
    Manga
    |> where(
      [manga],
      manga.source_path == fragment("'mangas/' || ?", manga.id) or
        manga.source_path == fragment("'mangas/' || ? || '.epub'", manga.id) or
        (is_nil(manga.source_path) and fragment("cardinality(?) > 0", manga.files))
    )
    |> Repo.all()
  end

  defp legacy_covers do
    OriginalSeries
    |> where(
      [series],
      like(series.cover, "/uploads/series/%") and not like(series.cover, "/uploads/series/%/%")
    )
    |> Repo.all()
  end

  defp move_manga(manga) do
    from = Manga.source_path(manga)
    extension = Path.extname(from)
    {folder, name} = MangaImports.upload_location(manga, extension)

    {from, Path.join(folder, name <> extension)}
    |> move_to_location(folder, name, extension)
    |> save_location(manga.id)
  end

  # A manga titled after its id is there already.
  defp move_to_location({same, same}, _folder, _name, _extension), do: {:ok, same}

  defp move_to_location({from, _preferred}, folder, name, extension) do
    to = Library.free_path(folder, name, extension)

    case Library.move_entry(from, to) do
      :ok -> {:ok, to}
      error -> error
    end
  end

  defp save_location({:ok, path}, id) do
    path
    |> Library.content(Library.page_files(path))
    |> Map.merge(%{source_path: path, updated_at: DateTime.utc_now(:second)})
    |> Enum.to_list()
    |> then(&Repo.update_all(where(Manga, [manga], manga.id == ^id), set: &1))

    :ok
  end

  defp save_location({:error, _reason}, _id), do: :skipped

  # sobelow_skip ["Traversal"]
  defp move_cover(%OriginalSeries{cover: "/uploads/series/" <> file} = original_series) do
    "series"
    |> Path.join(URI.decode(file))
    |> Library.absolute_path()
    |> existing_cover()
    |> store_legacy_cover(original_series)
  end

  defp existing_cover({:ok, path}), do: {File.regular?(path), path}
  defp existing_cover(:error), do: {false, nil}

  defp store_legacy_cover({false, _path}, _original_series), do: :skipped

  defp store_legacy_cover({true, path}, original_series) do
    cover = CoverUploads.move!(path, OriginalSeries.folder_path(original_series))

    OriginalSeries
    |> where([series], series.id == ^original_series.id)
    |> Repo.update_all(set: [cover: cover, updated_at: DateTime.utc_now(:second)])

    :ok
  end
end
