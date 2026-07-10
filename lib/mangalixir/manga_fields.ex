defmodule Mangalixir.MangaFields do
  @moduledoc """
  Catalog values used when loading mangas.
  """

  import Ecto.Query, warn: false

  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Repo

  def kinds, do: MangaField.kinds()

  def list_manga_fields do
    MangaField
    |> order_by([field], asc: field.kind, asc: field.name)
    |> Repo.all()
  end

  def list_manga_fields(kind) when is_binary(kind) do
    MangaField
    |> where([field], field.kind == ^kind)
    |> order_by([field], asc: field.name)
    |> Repo.all()
  end

  def grouped_manga_fields do
    Enum.into(kinds(), %{}, fn kind -> {kind, list_manga_fields(kind)} end)
  end

  def get_manga_field!(id) do
    Repo.get!(MangaField, id)
  end

  def create_manga_field(attrs \\ %{}) do
    %MangaField{}
    |> MangaField.changeset(attrs)
    |> Repo.insert()
  end

  def get_or_create_manga_field(attrs \\ %{}) do
    changeset = MangaField.changeset(%MangaField{}, attrs)
    kind = Ecto.Changeset.get_field(changeset, :kind)
    name = Ecto.Changeset.get_field(changeset, :name)

    case Repo.get_by(MangaField, kind: kind, name: name) do
      %MangaField{} = manga_field ->
        {:ok, manga_field}

      nil ->
        insert_manga_field(changeset, kind, name)
    end
  end

  defp insert_manga_field(changeset, kind, name) do
    case Repo.insert(changeset) do
      {:ok, manga_field} ->
        {:ok, manga_field}

      {:error, changeset} ->
        find_manga_field_after_insert_error(changeset, kind, name)
    end
  end

  defp find_manga_field_after_insert_error(changeset, kind, name) do
    case Repo.get_by(MangaField, kind: kind, name: name) do
      %MangaField{} = manga_field -> {:ok, manga_field}
      nil -> {:error, changeset}
    end
  end

  def delete_manga_field(%MangaField{} = manga_field) do
    Repo.delete(manga_field)
  end

  def change_manga_field(%MangaField{} = manga_field, attrs \\ %{}) do
    MangaField.changeset(manga_field, attrs)
  end
end
