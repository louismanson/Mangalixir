defmodule Mangalixir.Mangas do
  @moduledoc """
  The Mangas context.
  """

  import Ecto.Query, warn: false

  alias Ecto.Adapters.SQL
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.Series
  alias Mangalixir.Repo

  @search_text_fields [:title, :alternative_title, :circle, :description, :type, :language]
  @search_array_fields [:artists, :tags, :parodys, :characters]

  def list_mangas do
    Manga
    |> preload(:series)
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  def list_series do
    Series
    |> order_by([series], asc: series.name)
    |> Repo.all()
  end

  def get_series_by_name!(name) when is_binary(name) do
    Series
    |> where([series], series.name == ^Series.normalize_name(name))
    |> preload(
      mangas: ^from(manga in Manga, order_by: [asc: manga.inserted_at], preload: [:series])
    )
    |> Repo.one!()
  end

  def get_or_create_series(name) when is_binary(name) do
    name = Series.normalize_name(name)

    case Repo.get_by(Series, name: name) do
      %Series{} = series ->
        {:ok, series}

      nil ->
        %Series{}
        |> Series.changeset(%{name: name})
        |> Repo.insert()
        |> case do
          {:ok, series} -> {:ok, series}
          {:error, _changeset} -> find_series_after_insert_error(name)
        end
    end
  end

  def get_or_create_series(_name), do: {:error, :invalid_series}

  def search_mangas(query) when is_binary(query) do
    search_terms = search_terms(query)

    if search_terms == [] do
      list_mangas()
    else
      Manga
      |> preload(:series)
      |> where(^search_filter(search_terms))
      |> order_by([manga], desc: manga.inserted_at)
      |> Repo.all()
    end
  end

  def search_mangas(_query), do: list_mangas()

  def list_mangas_by_tag(tag) when is_binary(tag) do
    list_mangas_by_field("tag", tag)
  end

  def list_mangas_by_field("artist", value) when is_binary(value) do
    list_mangas_by_array_field(:artists, value)
  end

  def list_mangas_by_field("tag", value) when is_binary(value) do
    list_mangas_by_array_field(:tags, value)
  end

  def list_mangas_by_field("circle", value) when is_binary(value) do
    list_mangas_by_text_field(:circle, value)
  end

  def list_mangas_by_field("type", value) when is_binary(value) do
    list_mangas_by_text_field(:type, value)
  end

  def list_mangas_by_field("language", value) when is_binary(value) do
    list_mangas_by_text_field(:language, value)
  end

  def list_mangas_by_field("character", value) when is_binary(value) do
    list_mangas_by_array_field(:characters, value)
  end

  def list_mangas_by_field("parody", value) when is_binary(value) do
    list_mangas_by_array_field(:parodys, value)
  end

  def list_mangas_by_field("series", value) when is_binary(value) do
    series = get_series_by_name!(value)
    series.mangas
  end

  defp list_mangas_by_array_field(field_name, value) do
    Manga
    |> preload(:series)
    |> where([manga], ^value in field(manga, ^field_name))
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  defp list_mangas_by_text_field(field_name, value) do
    Manga
    |> preload(:series)
    |> where([manga], field(manga, ^field_name) == ^value)
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  def get_manga!(id) do
    Manga
    |> preload(:series)
    |> Repo.get!(id)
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

  defp find_series_after_insert_error(name) do
    case Repo.get_by(Series, name: name) do
      %Series{} = series -> {:ok, series}
      nil -> {:error, :invalid_series}
    end
  end

  defp search_terms(query) do
    query
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.split(" ", trim: true)
  end

  defp escape_like(query) do
    String.replace(query, ~r/([%_\\])/, "\\\\\\1")
  end

  defp search_filter(search_terms) do
    Enum.reduce(search_terms, dynamic(true), fn search_term, filter ->
      dynamic([manga], ^filter and ^search_term_filter(search_term))
    end)
  end

  defp search_term_filter(search_term) do
    if String.contains?(search_term, ":") do
      exact_array_search_filter(search_term)
    else
      fuzzy_search_filter(search_term)
    end
  end

  defp exact_array_search_filter(search_term) do
    Enum.reduce(@search_array_fields, dynamic(false), &exact_array_field(&2, &1, search_term))
  end

  defp fuzzy_search_filter(search_term) do
    like_query = "%#{escape_like(search_term)}%"

    @search_text_fields
    |> Enum.reduce(dynamic(false), &search_text_field(&2, &1, like_query))
    |> then(fn filter ->
      Enum.reduce(
        @search_array_fields,
        filter,
        &search_array_field(&2, &1, search_term, like_query)
      )
    end)
  end

  defp search_text_field(filter, field_name, like_query) do
    dynamic([manga], ^filter or ilike(field(manga, ^field_name), ^like_query))
  end

  defp exact_array_field(filter, field_name, search_term) do
    dynamic([manga], ^filter or fragment("? = ANY(?)", ^search_term, field(manga, ^field_name)))
  end

  defp search_array_field(filter, field_name, search_term, like_query) do
    dynamic(
      [manga],
      ^filter or
        fragment("? = ANY(?)", ^search_term, field(manga, ^field_name)) or
        fragment("array_to_string(?, ' ') ILIKE ?", field(manga, ^field_name), ^like_query)
    )
  end
end
