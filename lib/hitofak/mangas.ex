defmodule HitoFak.Mangas do
  @moduledoc """
  The Mangas context.
  """

  import Ecto.Query, warn: false

  alias HitoFak.Mangas.Manga
  alias HitoFak.Repo

  def list_mangas do
    Manga
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  def get_manga!(id) do
    Repo.get!(Manga, id)
  end

  def create_manga(attrs \\ %{}) do
    %Manga{}
    |> Manga.changeset(attrs)
    |> Repo.insert()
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
