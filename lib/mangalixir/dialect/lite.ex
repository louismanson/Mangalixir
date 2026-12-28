defmodule Mangalixir.Dialect.Lite do
  @moduledoc """
  The queries of `Mangalixir.Dialect` in SQLite, where a list field is JSON
  text. Triggers keep the match keys of the series names in the
  `original_series_keys` and `manga_series_keys` tables.
  """

  @behaviour Mangalixir.Dialect

  import Ecto.Query

  alias Mangalixir.MangaFields.MangaField

  @impl true
  def contains_text(field_name, pattern),
    do: dynamic([row], fragment("? LIKE ? ESCAPE '\\'", field(row, ^field_name), ^pattern))

  @impl true
  def any_contains_text(field_name, pattern) do
    dynamic(
      [row],
      fragment(
        "(SELECT group_concat(value, ' ') FROM json_each(?)) LIKE ? ESCAPE '\\'",
        field(row, ^field_name),
        ^pattern
      )
    )
  end

  @impl true
  def overlaps(field_name, values) do
    dynamic(
      [row],
      fragment(
        "EXISTS (SELECT 1 FROM json_each(?) WHERE value IN (SELECT value FROM json_each(?)))",
        field(row, ^field_name),
        type(^values, {:array, :string})
      )
    )
  end

  @impl true
  def append(field_name, items) do
    dynamic(
      [row],
      fragment(
        """
        (SELECT json_group_array(json(value)) FROM (
          SELECT value FROM json_each(?) UNION ALL SELECT value FROM json_each(?)
        ))
        """,
        field(row, ^field_name),
        type(^items, {:array, :map})
      )
    )
  end

  @impl true
  def list_values(query, field_name) do
    query
    |> join(:inner, [row], value in fragment("json_each(?)", field(row, ^field_name)), on: true)
    |> select([row, ..., value], %{name: value.value})
  end

  @impl true
  def sum_lengths(query, field_name) do
    select(
      query,
      [row],
      coalesce(sum(fragment("json_array_length(?)", field(row, ^field_name))), 0)
    )
  end

  @impl true
  def original_series_named(keys) do
    named =
      from(name in "original_series_keys",
        where: name.key in ^keys,
        select: name.original_series_id
      )

    dynamic([original_series], original_series.id in subquery(named))
  end

  @impl true
  def parody_of(keys) do
    parodies =
      from(series in "manga_series_keys", where: series.key in ^keys, select: series.manga_id)

    dynamic([manga], manga.id in subquery(parodies))
  end

  @impl true
  def parodies_of_parent(query) do
    parodies =
      from(series in "manga_series_keys",
        join: name in "original_series_keys",
        on: name.key == series.key,
        where: name.original_series_id == parent_as(:original_series).id,
        select: series.manga_id
      )

    where(query, [manga], manga.id in subquery(parodies))
  end

  @impl true
  def sync_manga_ids(_id), do: :ok

  @doc """
  The SQL of `Mangalixir.MangaFields.MangaField.match_key/1` for `expression`,
  an already normalized name.

  ## Examples

      iex> match_key_sql("value")
      "replace(replace(value,' ',''),'_','')"

  """
  def match_key_sql(expression) do
    pattern = Regex.compile!("\\A#{MangaField.match_key_pattern()}\\z", "u")

    [0x0..0xD7FF, 0xE000..0xFFFF]
    |> Enum.concat()
    |> Enum.map(&<<&1::utf8>>)
    |> Enum.filter(&Regex.match?(pattern, &1))
    |> Enum.reduce(expression, &"replace(#{&2},'#{String.replace(&1, "'", "''")}','')")
  end
end
