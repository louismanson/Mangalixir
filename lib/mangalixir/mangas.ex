defmodule Mangalixir.Mangas do
  @moduledoc """
  The Mangas context.
  """

  import Ecto.Query, warn: false

  alias Ecto.Adapters.SQL
  alias Mangalixir.Library
  alias Mangalixir.MangaFields
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Mangas.CoverUploads
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.Pagination
  alias Mangalixir.Repo

  @search_text_fields [:title, :alternative_title, :circle, :description, :type, :language]
  @search_array_fields [:artists, :tags, :series, :characters]

  # `MangaField.match_key/1` in SQL: series names are compared without spaces
  # or punctuation. A name with nothing left is NULL, so it matches nothing.
  defmacrop series_key(name) do
    quote do
      fragment(
        "NULLIF(regexp_replace(?, ?, '', 'g'), '')",
        unquote(name),
        ^MangaField.match_key_pattern()
      )
    end
  end

  defmacrop series_keys(names) do
    quote do
      fragment(
        "ARRAY(SELECT NULLIF(regexp_replace(name, ?, '', 'g'), '') FROM unnest(?) AS name)",
        ^MangaField.match_key_pattern(),
        unquote(names)
      )
    end
  end

  @doc """
  Lists every manga, newest first. Pass `include_parodies: false` to leave the
  parodies out, and `exclude_tags: tags` to leave out the mangas that have any
  of `tags`. The queries below that list mangas take the same options.
  """
  def list_mangas(opts \\ []) when is_list(opts) do
    Manga
    |> filter_parodies(Keyword.get(opts, :include_parodies, true))
    |> exclude_tags(opts)
    |> preload(:original_series)
    |> order_by([manga], desc: manga.inserted_at)
    |> Repo.all()
  end

  def list_original_series do
    OriginalSeries
    |> order_by([original_series], asc: original_series.name)
    |> Repo.all()
  end

  def list_original_series_with_counts(opts \\ []) do
    OriginalSeries
    |> with_original_series_counts(opts)
    |> order_by([original_series], asc: original_series.name)
    |> Repo.all()
  end

  def count_original_series, do: Repo.aggregate(OriginalSeries, :count)

  def get_original_series!(id), do: Repo.get!(OriginalSeries, id)

  def get_original_series(id), do: Repo.get(OriginalSeries, id)

  @doc """
  The original series called `name`, either its main name or one of its
  alternative names, compared without spaces or punctuation. The exact main
  name wins, then any main name, then an alternative one.
  """
  def get_original_series_by_name(name) when is_binary(name) do
    name
    |> MangaField.match_key()
    |> original_series_by_key(OriginalSeries.normalize_name(name))
  end

  defp original_series_by_key("", _normalized), do: nil

  defp original_series_by_key(key, normalized) do
    OriginalSeries
    |> where(
      [original_series],
      series_key(original_series.name) == ^key or
        fragment("? = ANY(?)", ^key, series_keys(original_series.alternative_names))
    )
    |> order_by([original_series],
      desc: original_series.name == ^normalized,
      desc: series_key(original_series.name) == ^key,
      asc: original_series.id
    )
    |> limit(1)
    |> Repo.one()
  end

  def get_original_series_by_name!(name, opts \\ []) when is_binary(name) do
    OriginalSeries
    |> where([original_series], original_series.name == ^OriginalSeries.normalize_name(name))
    |> with_original_series_counts(opts)
    |> preload(chapters: ^exclude_tags(chapters_query(), opts))
    |> Repo.one!()
  end

  @doc """
  The original series that any of `names` refers to, by main or alternative
  name, compared without spaces or punctuation.
  """
  def list_original_series_by_names(names) when is_list(names) do
    keys = match_keys(names)

    OriginalSeries
    |> where(
      [original_series],
      fragment("? = ANY(?::text[])", series_key(original_series.name), ^keys) or
        fragment("? && ?::text[]", series_keys(original_series.alternative_names), ^keys)
    )
    |> order_by([original_series], asc: original_series.name)
    |> Repo.all()
  end

  def create_original_series(attrs \\ %{}, metadata \\ %{}) do
    %OriginalSeries{}
    |> OriginalSeries.changeset(attrs)
    |> OriginalSeries.metadata_changeset(metadata)
    |> Ecto.Changeset.prepare_changes(&store_original_series_cover/1)
    |> Repo.insert()
  end

  @doc """
  The original series named `attrs.name`, created with `attrs` and the
  `metadata` attrs of `OriginalSeries.metadata_changeset/2` when there is none.
  Returns `{:ok, series, :created}` or `{:ok, series, :found}`. Two callers
  creating the same series at once both get it.
  """
  def get_or_create_original_series(%{name: name} = attrs, metadata \\ %{})
      when is_binary(name) do
    case get_original_series_by_name(name) do
      nil -> attrs |> create_original_series(metadata) |> created_or_existing_series(name)
      %OriginalSeries{} = original_series -> {:ok, original_series, :found}
    end
  end

  defp created_or_existing_series({:ok, original_series}, _name),
    do: {:ok, original_series, :created}

  defp created_or_existing_series({:error, changeset}, name) do
    case get_original_series_by_name(name) do
      nil -> {:error, changeset}
      %OriginalSeries{} = original_series -> {:ok, original_series, :found}
    end
  end

  @doc """
  Sets the external metadata provider of a series and the state of its
  search, see `OriginalSeries.metadata_changeset/2`.
  """
  def update_original_series_metadata(%OriginalSeries{} = original_series, attrs) do
    original_series
    |> OriginalSeries.metadata_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Updates a series and brings its chapters in step: they are credited to the
  new author, take the new language, and the ones still titled after the
  series, such as "Naruto 5", take the new title.
  """
  def update_original_series(%OriginalSeries{} = original_series, attrs) do
    Repo.transaction(fn ->
      original_series
      |> OriginalSeries.changeset(attrs)
      |> Ecto.Changeset.prepare_changes(&store_original_series_cover/1)
      |> Repo.update()
      |> sync_chapters(original_series)
    end)
  end

  defp sync_chapters({:ok, updated}, previous) do
    sync_chapter_artists(
      OriginalSeries.artist_names(updated) != OriginalSeries.artist_names(previous),
      updated
    )

    sync_chapter_titles(
      Manga.series_title(updated) != Manga.series_title(previous),
      previous,
      updated
    )

    sync_chapter_languages(updated.language != previous.language, previous, updated)

    updated
  end

  defp sync_chapters({:error, changeset}, _previous), do: Repo.rollback(changeset)

  defp sync_chapter_artists(false = _author_changed?, _original_series), do: :ok

  defp sync_chapter_artists(true = _author_changed?, original_series) do
    original_series
    |> original_series_artists()
    |> set_chapter_artists(original_series.id)
  end

  # Without an author, the chapters keep their artists, as when they are saved.
  defp set_chapter_artists([], _series_id), do: :ok

  defp set_chapter_artists(artists, series_id) do
    series_id
    |> chapters_query()
    |> Repo.update_all(set: [artists: artists, updated_at: DateTime.utc_now(:second)])
  end

  defp sync_chapter_titles(false = _title_changed?, _previous, _updated), do: :ok

  # Only the chapters still titled after the series; a title the admin typed stays.
  defp sync_chapter_titles(true = _title_changed?, previous, updated) do
    updated.id
    |> chapters_query()
    |> where([manga], not is_nil(manga.chapter_number))
    |> select([manga], {manga.id, manga.title, manga.chapter_number})
    |> Repo.all()
    |> Enum.filter(fn {_id, title, number} ->
      title == Manga.default_chapter_title(previous, number)
    end)
    |> Enum.each(fn {id, _title, number} ->
      rename_chapter(id, Manga.default_chapter_title(updated, number))
    end)
  end

  defp sync_chapter_languages(false = _language_changed?, _previous, _updated), do: :ok

  # Without a language, the chapters keep theirs, as with the author.
  defp sync_chapter_languages(true, _previous, %OriginalSeries{language: nil}), do: :ok

  defp sync_chapter_languages(true, previous, %OriginalSeries{id: id, language: language}) do
    id
    |> chapters_query()
    |> order_by([manga], asc: manga.id)
    |> select([manga], map(manga, [:id, :chapter_number, :language]))
    |> Repo.all()
    |> chapters_to_relanguage(previous.language, language)
    |> set_chapter_language(language)
  end

  # A series keeps one chapter per number and language. When a number is there
  # in several languages, the chapter already in the new language, else the one
  # in the old language of the series, else the oldest, takes it; the other
  # translations keep theirs.
  defp chapters_to_relanguage(chapters, previous_language, language) do
    {unnumbered, numbered} = Enum.split_with(chapters, &is_nil(&1.chapter_number))

    numbered
    |> Enum.group_by(&Decimal.normalize(&1.chapter_number))
    |> Enum.map(fn {_number, same_number} ->
      chapter_taking_language(same_number, previous_language, language)
    end)
    |> Enum.concat(unnumbered)
    |> Enum.reject(&(&1.language == language))
    |> Enum.map(& &1.id)
  end

  defp chapter_taking_language([oldest | _rest] = chapters, previous_language, language) do
    Enum.find(chapters, &(&1.language == language)) ||
      Enum.find(chapters, &(&1.language == previous_language)) ||
      oldest
  end

  defp set_chapter_language([], _language), do: :ok

  defp set_chapter_language(ids, language) do
    Manga
    |> where([manga], manga.id in ^ids)
    |> Repo.update_all(set: [language: language, updated_at: DateTime.utc_now(:second)])
  end

  defp rename_chapter(id, title) do
    Manga
    |> where([manga], manga.id == ^id)
    |> Repo.update_all(set: [title: title, updated_at: DateTime.utc_now(:second)])
  end

  @doc """
  Deletes a series, such as a duplicate the library scan made. Its chapters
  stay in the library as standalone mangas: they lose the series and their
  chapter number, and keep their titles and folders.
  """
  def delete_original_series(%OriginalSeries{id: id} = original_series) do
    Ecto.Multi.new()
    |> Ecto.Multi.update_all(:chapters, chapters_query(id),
      set: [original_series_id: nil, chapter_number: nil, updated_at: DateTime.utc_now(:second)]
    )
    |> Ecto.Multi.delete(:original_series, original_series)
    |> Repo.transaction()
    |> deleted_original_series()
  end

  defp deleted_original_series({:ok, %{original_series: original_series}}),
    do: {:ok, original_series}

  defp deleted_original_series({:error, _step, reason, _changes}), do: {:error, reason}

  defp chapters_query(series_id),
    do: where(Manga, [manga], manga.original_series_id == ^series_id)

  defp store_original_series_cover(changeset) do
    changeset
    |> Ecto.Changeset.get_change(:cover_file)
    |> put_stored_cover(changeset)
  end

  defp put_stored_cover(nil, changeset), do: changeset

  defp put_stored_cover(%Plug.Upload{} = upload, changeset),
    do: Ecto.Changeset.put_change(changeset, :cover, CoverUploads.store!(upload))

  def change_original_series(%OriginalSeries{} = original_series, attrs \\ %{}) do
    OriginalSeries.changeset(original_series, attrs)
  end

  def list_chapters_for_original_series(series, opts \\ [])

  def list_chapters_for_original_series(series_id, opts) when is_integer(series_id) do
    series_id
    |> chapters_for_series_query(opts)
    |> Repo.all()
  end

  def list_chapters_for_original_series(%OriginalSeries{id: id}, opts),
    do: list_chapters_for_original_series(id, opts)

  @doc """
  One page of the chapters of an original series, see `Mangalixir.Pagination`.
  Takes the options of `list_mangas/1` and the pagination ones.
  """
  def paginate_chapters_for_original_series(%OriginalSeries{id: id}, opts) do
    id
    |> chapters_for_series_query(opts)
    |> Pagination.paginate(opts)
  end

  defp chapters_for_series_query(series_id, opts) do
    chapters_query()
    |> where([manga], manga.original_series_id == ^series_id)
    |> exclude_tags(opts)
    |> preload(:original_series)
  end

  @doc """
  The mangas that parody an original series under any of its names.
  """
  def list_parodies_for_original_series(%OriginalSeries{} = original_series, opts \\ []) do
    original_series
    |> OriginalSeries.series_names()
    |> series_mangas_query(opts)
    |> Repo.all()
  end

  @doc """
  One page of the mangas that parody an original series, see
  `Mangalixir.Pagination`. Takes the same options as
  `paginate_chapters_for_original_series/2`.
  """
  def paginate_parodies_for_original_series(%OriginalSeries{} = original_series, opts) do
    original_series
    |> OriginalSeries.series_names()
    |> series_mangas_query(opts)
    |> Pagination.paginate(opts)
  end

  def list_mangas_by_series(name, opts \\ []) when is_binary(name) do
    [name]
    |> series_mangas_query(opts)
    |> Repo.all()
  end

  defp series_mangas_query(names, opts) do
    names
    |> match_keys()
    |> then(&where(Manga, [manga], fragment("? && ?::text[]", series_keys(manga.series), ^&1)))
    |> exclude_tags(opts)
    |> order_by([manga], desc: manga.inserted_at)
    |> preload(:original_series)
  end

  @doc """
  Returns every name used in `Manga.series` with how many mangas parody it,
  and the original series with that name when it exists.
  """
  def list_series_names_with_counts(opts \\ []) do
    from(manga in Manga, select: %{name: fragment("unnest(?)", manga.series)})
    |> exclude_tags(opts)
    |> subquery()
    |> then(
      &from(series in &1,
        left_join: original_series in OriginalSeries,
        on:
          series_key(original_series.name) == series_key(series.name) or
            fragment(
              "? = ANY(?)",
              series_key(series.name),
              series_keys(original_series.alternative_names)
            ),
        group_by: [series.name, original_series.id],
        order_by: [asc: series.name],
        select: %{name: series.name, manga_count: count(), original_series: original_series}
      )
    )
    |> Repo.all()
  end

  defp chapters_query do
    from(manga in Manga, order_by: [asc: manga.chapter_number, asc: manga.inserted_at])
  end

  defp with_original_series_counts(query, opts) do
    visible_mangas = exclude_tags(Manga, opts)

    from(original_series in query,
      as: :original_series,
      select_merge: %{
        chapter_count:
          subquery(
            from(manga in visible_mangas,
              where: manga.original_series_id == parent_as(:original_series).id,
              select: count()
            )
          ),
        parody_count:
          subquery(
            from(manga in visible_mangas,
              where:
                fragment(
                  "? && array_prepend(?, ?)",
                  series_keys(manga.series),
                  series_key(parent_as(:original_series).name),
                  series_keys(parent_as(:original_series).alternative_names)
                ),
              select: count()
            )
          ),
        latest_chapter_at:
          subquery(
            from(manga in visible_mangas,
              where: manga.original_series_id == parent_as(:original_series).id,
              select: max(manga.inserted_at)
            )
          )
      }
    )
  end

  def original_chapter?(manga), do: Manga.original_chapter?(manga)
  def parody?(manga), do: Manga.parody?(manga)

  def get_adjacent_chapters(manga, opts \\ [])

  def get_adjacent_chapters(%Manga{original_series_id: series_id} = current_manga, opts)
      when not is_nil(series_id) do
    chapters = list_chapters_for_original_series(series_id, opts)
    find_adjacent_chapters(chapters, current_manga.id)
  end

  def get_adjacent_chapters(_manga, _opts), do: {nil, nil}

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

  def get_original_series_for_manga(%Manga{series: series}),
    do: list_original_series_by_names(series)

  def search_mangas(query, opts \\ [])

  def search_mangas(query, opts) when is_binary(query) and is_list(opts) do
    query
    |> search_mangas_query(opts)
    |> Repo.all()
  end

  def search_mangas(_query, opts), do: search_mangas("", opts)

  @doc """
  One page of `search_mangas/2`, see `Mangalixir.Pagination` for the
  `:page` and `:per_page` options.
  """
  def paginate_search_mangas(query, opts) when is_binary(query) and is_list(opts) do
    query
    |> search_mangas_query(opts)
    |> Pagination.paginate(opts)
  end

  def paginate_search_mangas(_query, opts), do: paginate_search_mangas("", opts)

  defp search_mangas_query(query, opts) do
    opts
    |> Keyword.get(:standalone_only, false)
    |> search_base_query()
    |> filter_parodies(Keyword.get(opts, :include_parodies, true))
    |> exclude_tags(opts)
    |> filter_by_search_terms(search_terms(query))
    |> preload(:original_series)
    |> order_by([manga], desc: manga.inserted_at)
  end

  def search_original_series(query, opts \\ [])

  def search_original_series(query, opts) when is_binary(query) do
    query
    |> String.trim()
    |> original_series_search_query()
    |> with_original_series_counts(opts)
    |> order_by([original_series], asc: original_series.name)
    |> Repo.all()
  end

  def search_original_series(_query, opts), do: list_original_series_with_counts(opts)

  def list_mangas_by_tag(tag, opts \\ []) when is_binary(tag) do
    list_mangas_by_field("tag", tag, opts)
  end

  @doc """
  Lists the mangas that use `value` in the `kind` field. Pass
  `include_parodies: false` to leave the parodies out of artists, tags,
  circles, types, languages and characters. `exclude_tags` applies to every
  kind, see `list_mangas/1`.
  """
  def list_mangas_by_field(kind, value, opts \\ []) when is_binary(value) do
    kind
    |> mangas_by_field_query(value, opts)
    |> Repo.all()
  end

  @doc """
  One page of `list_mangas_by_field/3`, see `Mangalixir.Pagination` for the
  `:page` and `:per_page` options.
  """
  def paginate_mangas_by_field(kind, value, opts \\ []) when is_binary(value) do
    kind
    |> mangas_by_field_query(value, opts)
    |> Pagination.paginate(opts)
  end

  defp mangas_by_field_query("artist", value, opts), do: array_field_query(:artists, value, opts)
  defp mangas_by_field_query("tag", value, opts), do: array_field_query(:tags, value, opts)
  defp mangas_by_field_query("circle", value, opts), do: text_field_query(:circle, value, opts)
  defp mangas_by_field_query("type", value, opts), do: text_field_query(:type, value, opts)

  defp mangas_by_field_query("language", value, opts),
    do: text_field_query(:language, value, opts)

  defp mangas_by_field_query("character", value, opts),
    do: array_field_query(:characters, value, opts)

  defp mangas_by_field_query("series", value, opts),
    do: series_mangas_query([value], Keyword.take(opts, [:exclude_tags]))

  defp mangas_by_field_query("original_series", value, opts) do
    value
    |> get_original_series_by_name()
    |> original_series_chapters_query(Keyword.take(opts, [:exclude_tags]))
  end

  defp original_series_chapters_query(%OriginalSeries{id: id}, opts),
    do: chapters_for_series_query(id, opts)

  defp original_series_chapters_query(nil, _opts), do: from(manga in Manga, where: false)

  defp array_field_query(field_name, value, opts) do
    Manga
    |> filter_parodies(Keyword.get(opts, :include_parodies, true))
    |> exclude_tags(opts)
    |> preload(:original_series)
    |> where([manga], ^value in field(manga, ^field_name))
    |> order_by([manga], desc: manga.inserted_at)
  end

  defp text_field_query(field_name, value, opts) do
    Manga
    |> filter_parodies(Keyword.get(opts, :include_parodies, true))
    |> exclude_tags(opts)
    |> preload(:original_series)
    |> where([manga], field(manga, ^field_name) == ^value)
    |> order_by([manga], desc: manga.inserted_at)
  end

  @doc """
  Gets a manga by id. With `exclude_tags: tags`, a manga that has any of `tags`
  raises `Ecto.NoResultsError` too, so its page answers as not found.
  """
  def get_manga!(id, opts \\ []) do
    Manga
    |> preload(:original_series)
    |> exclude_tags(opts)
    |> Repo.get!(id)
  end

  @doc """
  Creates a manga. `source` sets the fields the app tracks about the folder
  of its pages, see `Manga.source_changeset/2`.
  """
  def create_manga(attrs \\ %{}, source \\ %{}) do
    {manga, attrs} = manga_with_imported_id(attrs)

    manga
    |> manga_changeset(attrs)
    |> Manga.source_changeset(source)
    |> Repo.insert()
    |> tap(&sync_imported_manga_id(&1, manga))
  end

  defp manga_with_imported_id(%{id: id} = attrs) when is_integer(id) and id > 0 do
    manga =
      from(manga in Manga, where: manga.id == ^id)
      |> Repo.exists?()
      |> imported_manga(id)

    {manga, Map.delete(attrs, :id)}
  end

  defp manga_with_imported_id(attrs), do: {%Manga{}, attrs}

  defp imported_manga(true = _id_taken?, _id), do: %Manga{}
  defp imported_manga(false = _id_taken?, id), do: %Manga{id: id}

  # Keeps the id sequence ahead of ids imported from the source metadata.
  defp sync_imported_manga_id({:ok, %Manga{id: id}}, %Manga{id: id}),
    do: sync_manga_id_sequence(id)

  defp sync_imported_manga_id(_result, _manga), do: :ok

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
    |> manga_changeset(attrs)
    |> Repo.update()
  end

  defp manga_changeset(manga, attrs) do
    changeset = Manga.changeset(manga, attrs)

    changeset
    |> Ecto.Changeset.get_field(:original_series_id)
    |> manga_original_series()
    |> then(&apply_original_series(changeset, &1))
  end

  defp manga_original_series(nil), do: nil
  defp manga_original_series(id), do: Repo.get(OriginalSeries, id)

  defp apply_original_series(changeset, nil), do: Manga.reject_own_series(changeset, nil)

  # Official chapters are always credited to the original series' author.
  defp apply_original_series(changeset, %OriginalSeries{name: name} = original_series) do
    changeset
    |> Manga.reject_own_series(name)
    |> put_original_series_artists(original_series_artists(original_series))
  end

  defp put_original_series_artists(changeset, []), do: changeset

  defp put_original_series_artists(changeset, artists),
    do: Ecto.Changeset.put_change(changeset, :artists, artists)

  defp original_series_artists(original_series) do
    original_series
    |> OriginalSeries.artist_names()
    |> Enum.map(&MangaFields.get_or_create_manga_field(%{kind: "artist", name: &1}))
    |> Enum.flat_map(&artist_name/1)
  end

  defp artist_name({:ok, artist}), do: [artist.name]
  defp artist_name({:error, _changeset}), do: []

  def update_manga_source(%Manga{} = manga, attrs) do
    manga
    |> Manga.source_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  What the library scan needs to know about every manga: its id, the folder
  of its pages, their fingerprint and their URLs.
  """
  def list_manga_sources do
    Manga
    |> select([manga], %{
      id: manga.id,
      source_path: manga.source_path,
      content_signature: manga.content_signature,
      files: manga.files,
      original_series_id: manga.original_series_id,
      language: manga.language
    })
    |> Repo.all()
    |> Enum.map(&Map.put(&1, :source_path, Manga.source_path(struct(Manga, &1))))
  end

  @doc """
  Deletes a manga and the folder of its pages, so the library scan doesn't
  import it again.
  """
  def delete_manga(%Manga{} = manga) do
    with {:ok, manga} <- Repo.delete(manga) do
      manga
      |> Manga.source_path()
      |> Library.remove_folder()

      {:ok, manga}
    end
  end

  def change_manga(%Manga{} = manga, attrs \\ %{}) do
    Manga.changeset(manga, attrs)
  end

  defp search_base_query(true = _standalone_only?) do
    from(manga in Manga, where: is_nil(manga.original_series_id))
  end

  defp search_base_query(false = _standalone_only?), do: Manga

  # A parody lists the original series it parodies in `series`, see `Manga.parody?/1`.
  defp filter_parodies(query, true = _include_parodies?), do: query

  defp filter_parodies(query, false = _include_parodies?),
    do: where(query, [manga], fragment("cardinality(?) = 0", manga.series))

  defp exclude_tags(query, opts) do
    opts
    |> Keyword.get(:exclude_tags, [])
    |> filter_tags(query)
  end

  defp filter_tags([], query), do: query

  # `&&` is true when the two arrays share any value.
  defp filter_tags(tags, query) when is_list(tags) do
    where(
      query,
      [manga],
      not fragment("? && ?", manga.tags, type(^tags, {:array, :string}))
    )
  end

  defp filter_by_search_terms(query, []), do: query
  defp filter_by_search_terms(query, search_terms), do: where(query, ^search_filter(search_terms))

  defp original_series_search_query(""), do: OriginalSeries

  defp original_series_search_query(term) do
    like = "%#{escape_like(term)}%"
    key = MangaField.match_key(term)

    where(
      OriginalSeries,
      [original_series],
      ilike(original_series.name, ^like) or
        ilike(original_series.display_title, ^like) or
        ilike(original_series.author, ^like) or
        fragment("array_to_string(?, ' ') ILIKE ?", original_series.alternative_names, ^like) or
        series_key(original_series.name) == ^key or
        fragment("? = ANY(?)", ^key, series_keys(original_series.alternative_names))
    )
  end

  defp match_keys(names) do
    names
    |> Enum.map(&MangaField.match_key/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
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
    search_term
    |> String.contains?(":")
    |> term_filter(search_term)
  end

  defp term_filter(true = _field_value?, search_term), do: exact_array_search_filter(search_term)
  defp term_filter(false = _field_value?, search_term), do: fuzzy_search_filter(search_term)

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
