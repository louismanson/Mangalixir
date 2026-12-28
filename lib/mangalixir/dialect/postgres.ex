defmodule Mangalixir.Dialect.Postgres do
  @moduledoc """
  The queries of `Mangalixir.Dialect` in PostgreSQL.
  """

  @behaviour Mangalixir.Dialect

  import Ecto.Query

  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Repo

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

  @impl true
  def contains_text(field_name, pattern),
    do: dynamic([row], ilike(field(row, ^field_name), ^pattern))

  @impl true
  def any_contains_text(field_name, pattern) do
    dynamic([row], fragment("array_to_string(?, ' ') ILIKE ?", field(row, ^field_name), ^pattern))
  end

  @impl true
  def overlaps(field_name, values) do
    dynamic(
      [row],
      fragment("? && ?", field(row, ^field_name), type(^values, {:array, :string}))
    )
  end

  @impl true
  def append(field_name, items) do
    dynamic([row], fragment("? || ?", field(row, ^field_name), type(^items, {:array, :map})))
  end

  @impl true
  def list_values(query, field_name),
    do: select(query, [row], %{name: fragment("unnest(?)", field(row, ^field_name))})

  @impl true
  def sum_lengths(query, field_name) do
    select(query, [row], coalesce(sum(fragment("cardinality(?)", field(row, ^field_name))), 0))
  end

  @impl true
  def original_series_named(keys) do
    dynamic(
      [original_series],
      fragment("? = ANY(?::text[])", series_key(original_series.name), ^keys) or
        fragment("? && ?::text[]", series_keys(original_series.alternative_names), ^keys)
    )
  end

  @impl true
  def parody_of(keys),
    do: dynamic([manga], fragment("? && ?::text[]", series_keys(manga.series), ^keys))

  @impl true
  def parodies_of_parent(query) do
    where(
      query,
      [manga],
      fragment(
        "? && array_prepend(?, ?)",
        series_keys(manga.series),
        series_key(parent_as(:original_series).name),
        series_keys(parent_as(:original_series).alternative_names)
      )
    )
  end

  @impl true
  def sync_manga_ids(id) do
    Repo.query!(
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
end
