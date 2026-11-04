defmodule Mangalixir.MangaFields do
  @moduledoc """
  Catalog values used when loading mangas.
  """

  import Ecto.Query, warn: false

  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Repo

  @manga_fields_per_page 60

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

  @doc """
  How many values each list holds, with every kind present.
  """
  def count_manga_fields_by_kind do
    counts =
      MangaField
      |> group_by([field], field.kind)
      |> select([field], {field.kind, count(field.id)})
      |> Repo.all()
      |> Map.new()

    Map.new(kinds(), &{&1, Map.get(counts, &1, 0)})
  end

  @doc """
  One page of a list, alphabetical, optionally narrowed by a search term.

  The term is normalized like a stored name, so "big glasses" finds
  `female:big_glasses`. Pages past the end land on the last one.
  """
  def paginate_manga_fields(kind, opts \\ []) when is_binary(kind) do
    query =
      MangaField
      |> where([field], field.kind == ^kind)
      |> filter_by_search(opts |> Keyword.get(:search, "") |> MangaField.normalize_name())

    total = Repo.aggregate(query, :count)
    total_pages = max(div(total + @manga_fields_per_page - 1, @manga_fields_per_page), 1)
    page = opts |> Keyword.get(:page, 1) |> max(1) |> min(total_pages)

    entries =
      query
      |> order_by([field], asc: field.name)
      |> limit(^@manga_fields_per_page)
      |> offset(^((page - 1) * @manga_fields_per_page))
      |> Repo.all()

    %{
      entries: entries,
      total: total,
      page: page,
      total_pages: total_pages,
      per_page: @manga_fields_per_page
    }
  end

  defp filter_by_search(query, ""), do: query

  defp filter_by_search(query, search) do
    pattern = "%" <> String.replace(search, ~r/[\\%_]/, "\\\\\\0") <> "%"
    where(query, [field], ilike(field.name, ^pattern))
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
