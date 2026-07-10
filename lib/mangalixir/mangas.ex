defmodule Mangalixir.Mangas do
  @moduledoc """
  The Mangas context.
  """

  import Ecto.Query, warn: false

  alias Ecto.Adapters.SQL
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Repo

  def list_mangas do
    Manga
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  def list_mangas_by_tag(tag) when is_binary(tag) do
    Manga
    |> where([manga], ^tag in manga.tags)
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  def get_manga!(id) do
    Repo.get!(Manga, id)
  end

  def create_manga(attrs \\ %{}) do
    {manga, attrs} = manga_with_imported_id(attrs)

    result =
      manga
      |> Manga.changeset(attrs)
      |> Repo.insert()

    case result do
      {:ok, %Manga{id: id}} when manga.id == id ->
        sync_manga_id_sequence(id)

      _result ->
        :ok
    end

    result
  end

  defp manga_with_imported_id(%{id: id} = attrs) when is_integer(id) and id > 0 do
    manga =
      if Repo.exists?(from manga in Manga, where: manga.id == ^id) do
        %Manga{}
      else
        %Manga{id: id}
      end

    {manga, Map.delete(attrs, :id)}
  end

  defp manga_with_imported_id(attrs), do: {%Manga{}, attrs}

  defp sync_manga_id_sequence(id) do
    SQL.query!(
      Repo,
      """
      SELECT setval(
        pg_get_serial_sequence('mangas', 'id'),
        GREATEST((SELECT COALESCE(MAX(id), 1) FROM mangas), $1)
      )
      """,
      [id]
    )

    :ok
  end

  def update_manga(%Manga{} = manga, attrs) do
    manga
    |> Manga.changeset(attrs)
    |> Repo.update()
  end

  def delete_manga(%Manga{} = manga) do
    Repo.delete(manga)
  end

  def change_manga(%Manga{} = manga, attrs \\ %{}) do
    Manga.changeset(manga, attrs)
  end
end
