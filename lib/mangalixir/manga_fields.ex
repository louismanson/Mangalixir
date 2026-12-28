defmodule Mangalixir.MangaFields do
  @moduledoc """
  The catalog of values a manga can take: artists, tags, circles, types,
  languages and characters.
  """

  import Ecto.Query, warn: false

  alias Mangalixir.Dialect
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Pagination
  alias Mangalixir.Repo

  @manga_fields_per_page 60

  @doc """
  The kinds of values in the catalog.

  ## Examples

      iex> kinds()
      ["artist", "tag", "circle", "type", "language", "character"]

  """
  def kinds, do: MangaField.kinds()

  @doc """
  Every value of the catalog, or only those of one `kind`, by name.

  ## Examples

      iex> list_manga_fields()
      [%MangaField{kind: "artist"}, %MangaField{kind: "tag"}]

      iex> list_manga_fields("tag")
      [%MangaField{kind: "tag", name: "comedy"}]

  """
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

  @doc """
  The values of the catalog by kind, with every kind present.

  ## Examples

      iex> grouped_manga_fields()
      %{"artist" => [%MangaField{}], "tag" => [], ...}

  """
  def grouped_manga_fields do
    Enum.into(kinds(), %{}, fn kind -> {kind, list_manga_fields(kind)} end)
  end

  @doc """
  How many values each kind holds, with every kind present.

  ## Examples

      iex> count_manga_fields_by_kind()
      %{"artist" => 12, "tag" => 340, "circle" => 0, ...}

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

  ## Examples

      iex> paginate_manga_fields("tag", search: "big glasses", page: 1)
      %Pagination{entries: [%MangaField{name: "female:big_glasses"}], total: 1}

  """
  def paginate_manga_fields(kind, opts \\ []) when is_binary(kind) do
    MangaField
    |> where([field], field.kind == ^kind)
    |> filter_by_search(opts |> Keyword.get(:search, "") |> MangaField.normalize_name())
    |> order_by([field], asc: field.name)
    |> Pagination.paginate(page: Keyword.get(opts, :page, 1), per_page: @manga_fields_per_page)
  end

  defp filter_by_search(query, ""), do: query

  defp filter_by_search(query, search) do
    pattern = "%" <> String.replace(search, ~r/[\\%_]/, "\\\\\\0") <> "%"
    where(query, ^Dialect.contains_text(:name, pattern))
  end

  @doc """
  Gets a value of the catalog. Raises `Ecto.NoResultsError` when it is missing.

  ## Examples

      iex> get_manga_field!(123)
      %MangaField{}

      iex> get_manga_field!(456)
      ** (Ecto.NoResultsError)

  """
  def get_manga_field!(id) do
    Repo.get!(MangaField, id)
  end

  @doc """
  Adds a value to the catalog.

  ## Examples

      iex> create_manga_field(%{kind: "tag", name: "Comedy"})
      {:ok, %MangaField{name: "comedy"}}

      iex> create_manga_field(%{kind: "genre", name: "Comedy"})
      {:error, %Ecto.Changeset{}}

  """
  def create_manga_field(attrs \\ %{}) do
    %MangaField{}
    |> MangaField.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  The value of the catalog with the kind and name of `attrs`, added when it
  is missing.

  ## Examples

      iex> get_or_create_manga_field(%{kind: "tag", name: "Comedy"})
      {:ok, %MangaField{name: "comedy"}}

  """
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

  @doc """
  Deletes a value of the catalog.

  ## Examples

      iex> delete_manga_field(manga_field)
      {:ok, %MangaField{}}

  """
  def delete_manga_field(%MangaField{} = manga_field) do
    Repo.delete(manga_field)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for the form of a catalog value.

  ## Examples

      iex> change_manga_field(manga_field)
      %Ecto.Changeset{data: %MangaField{}}

  """
  def change_manga_field(%MangaField{} = manga_field, attrs \\ %{}) do
    MangaField.changeset(manga_field, attrs)
  end
end
