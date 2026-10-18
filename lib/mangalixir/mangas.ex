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

  def list_series_with_counts do
    Series
    |> order_by([series], asc: series.name)
    |> preload(
      mangas:
        ^from(manga in Manga,
          order_by: [asc: manga.chapter_number, asc: manga.inserted_at],
          preload: [:series]
        )
    )
    |> Repo.all()
  end

  def get_series_by_name!(name) when is_binary(name) do
    Series
    |> where([series], series.name == ^Series.normalize_name(name))
    |> preload(
      mangas:
        ^from(manga in Manga,
          order_by: [asc: manga.chapter_number, asc: manga.inserted_at],
          preload: [:series]
        )
    )
    |> Repo.one!()
  end

  def list_chapters_for_series(series_id) when is_integer(series_id) do
    Manga
    |> where([manga], manga.series_id == ^series_id)
    |> order_by([manga], asc: manga.chapter_number, asc: manga.inserted_at)
    |> preload(:series)
    |> Repo.all()
  end

  def list_chapters_for_series(%Series{id: id}), do: list_chapters_for_series(id)

  def list_parodies_for_series(%Series{} = series) do
    terms = series_parody_search_terms(series)

    Manga
    |> where([manga], is_nil(manga.series_id))
    |> where(^parody_series_match_filter(terms))
    |> order_by([manga], desc: manga.inserted_at)
    |> preload(:series)
    |> Repo.all()
  end

  def list_parodies_for_series(name) when is_binary(name) do
    case Repo.get_by(Series, name: Series.normalize_name(name)) do
      %Series{} = series -> list_parodies_for_series(series)
      nil -> list_parodies_for_series(%Series{name: name})
    end
  end

  defp series_parody_search_terms(%Series{name: name, display_title: display_title}) do
    normalized_title = if display_title, do: Series.normalize_name(display_title), else: nil

    [name, Series.normalize_name(name), display_title, normalized_title]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.uniq()
  end

  defp parody_series_match_filter(terms) do
    Enum.reduce(terms, dynamic(false), fn term, dynamic_filter ->
      like_query = "%#{escape_like(term)}%"

      dynamic(
        [manga],
        ^dynamic_filter or
          fragment("? = ANY(?)", ^term, manga.parodys) or
          fragment("array_to_string(?, ' ') ILIKE ?", manga.parodys, ^like_query)
      )
    end)
  end

  def original_chapter?(manga), do: Manga.original_chapter?(manga)
  def parody?(manga), do: Manga.parody?(manga)
  def standalone_original?(manga), do: Manga.standalone_original?(manga)

  def get_adjacent_chapters(%Manga{series_id: series_id} = current_manga)
      when not is_nil(series_id) do
    chapters = list_chapters_for_series(series_id)
    find_adjacent_chapters(chapters, current_manga.id)
  end

  def get_adjacent_chapters(_manga), do: {nil, nil}

  defp find_adjacent_chapters(chapters, current_id) do
    case Enum.find_index(chapters, &(&1.id == current_id)) do
      nil ->
        {nil, nil}

      0 ->
        {nil, Enum.at(chapters, 1)}

      index ->
        {Enum.at(chapters, index - 1), Enum.at(chapters, index + 1)}
    end
  end

  def get_original_series_for_manga(%Manga{parodys: parodys})
      when is_list(parodys) and parodys != [] do
    normalized_names = Enum.map(parodys, &Series.normalize_name/1)

    Series
    |> where([series], series.name in ^normalized_names or series.name in ^parodys)
    |> Repo.all()
  end

  def get_original_series_for_manga(_manga), do: []

  def get_or_create_series(name, attrs \\ %{})

  def get_or_create_series(name, attrs) when is_binary(name) and is_map(attrs) do
    name = Series.normalize_name(name)

    case Repo.get_by(Series, name: name) do
      %Series{} = series ->
        {:ok, series}

      nil ->
        %Series{}
        |> Series.changeset(Map.put(attrs, :name, name))
        |> Repo.insert()
        |> case do
          {:ok, series} -> {:ok, series}
          {:error, _changeset} -> find_series_after_insert_error(name)
        end
    end
  end

  def get_or_create_series(_name, _attrs), do: {:error, :invalid_series}

  def update_series(%Series{} = series, attrs) do
    series
    |> Series.changeset(attrs)
    |> Repo.update()
  end

  def search_mangas(query, opts \\ [])

  def search_mangas(query, opts) when is_binary(query) and is_list(opts) do
    search_terms = search_terms(query)
    standalone_only? = Keyword.get(opts, :standalone_only, false)

    base_query =
      if standalone_only? do
        from(manga in Manga, where: is_nil(manga.series_id))
      else
        Manga
      end

    if search_terms == [] do
      base_query
      |> preload(:series)
      |> order_by([manga], desc: manga.inserted_at)
      |> Repo.all()
    else
      base_query
      |> preload(:series)
      |> where(^search_filter(search_terms))
      |> order_by([manga], desc: manga.inserted_at)
      |> Repo.all()
    end
  end

  def search_mangas(_query, opts), do: search_mangas("", opts)

  def search_series(query) when is_binary(query) do
    trimmed = String.trim(query)

    if trimmed == "" do
      list_series_with_counts()
    else
      like = "%#{escape_like(trimmed)}%"
      normalized = Series.normalize_name(trimmed)

      Series
      |> where(
        [series],
        ilike(series.name, ^like) or
          ilike(series.display_title, ^like) or
          ilike(series.author, ^like) or
          series.name == ^normalized
      )
      |> order_by([series], asc: series.name)
      |> preload(
        mangas:
          ^from(manga in Manga,
            order_by: [asc: manga.chapter_number, asc: manga.inserted_at],
            preload: [:series]
          )
      )
      |> Repo.all()
    end
  end

  def search_series(_query), do: list_series_with_counts()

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
