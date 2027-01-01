defmodule Mangalixir.Dialect do
  @moduledoc """
  The parts of the queries each database writes its own way. Each call goes to
  the dialect of the settings, or to `Mangalixir.Dialect.Postgres` without any:

      config :mangalixir, :repo, %{dialect: Mangalixir.Dialect.Postgres}

  Fields belong to the first table of the query.
  """

  @callback contains_text(atom(), String.t()) :: Ecto.Query.dynamic_expr()
  @callback any_contains_text(atom(), String.t()) :: Ecto.Query.dynamic_expr()
  @callback overlaps(atom(), [String.t()]) :: Ecto.Query.dynamic_expr()
  @callback append(atom(), [map()]) :: Ecto.Query.dynamic_expr()
  @callback list_values(Ecto.Queryable.t(), atom()) :: Ecto.Query.t()
  @callback sum_lengths(Ecto.Queryable.t(), atom()) :: Ecto.Query.t()
  @callback original_series_named([String.t()]) :: Ecto.Query.dynamic_expr()
  @callback parody_of([String.t()]) :: Ecto.Query.dynamic_expr()
  @callback parodies_of_parent(Ecto.Queryable.t()) :: Ecto.Query.t()
  @callback sync_manga_ids(pos_integer()) :: :ok

  @doc """
  Matches the rows whose text field contains `text`, in any case.

  ## Examples

      iex> contains_text(:title, "naruto")
      %Ecto.Query.DynamicExpr{}

  """
  def contains_text(field_name, text),
    do: adapter().contains_text(field_name, like_pattern(text))

  @doc """
  Matches the rows whose list field contains `text`, in any case.

  ## Examples

      iex> any_contains_text(:tags, "glasses")
      %Ecto.Query.DynamicExpr{}

  """
  def any_contains_text(field_name, text),
    do: adapter().any_contains_text(field_name, like_pattern(text))

  @doc """
  Matches the rows whose list field has any of `values`.

  ## Examples

      iex> overlaps(:tags, ["gore"])
      %Ecto.Query.DynamicExpr{}

  """
  def overlaps(field_name, values), do: adapter().overlaps(field_name, values)

  @doc """
  The list field followed by `items`, for an update.

  ## Examples

      iex> append(:errors, [%{"path" => "", "message" => "crashed"}])
      %Ecto.Query.DynamicExpr{}

  """
  def append(field_name, items), do: adapter().append(field_name, items)

  @doc """
  Selects every value of a list field as `:name`, one row each.

  ## Examples

      iex> list_values(Manga, :tags)
      %Ecto.Query{}

  """
  def list_values(query, field_name), do: adapter().list_values(query, field_name)

  @doc """
  Selects how many values a list field has in all the rows.

  ## Examples

      iex> sum_lengths(Manga, :files)
      %Ecto.Query{}

  """
  def sum_lengths(query, field_name), do: adapter().sum_lengths(query, field_name)

  @doc """
  Matches the original series with a name whose match key is one of `keys`,
  see `Mangalixir.MangaFields.MangaField.match_key/1`.

  ## Examples

      iex> original_series_named(["rentagirlfriend"])
      %Ecto.Query.DynamicExpr{}

  """
  def original_series_named(keys), do: adapter().original_series_named(keys)

  @doc """
  Matches the mangas that list a series whose match key is one of `keys`.

  ## Examples

      iex> parody_of(["rentagirlfriend"])
      %Ecto.Query.DynamicExpr{}

  """
  def parody_of(keys), do: adapter().parody_of(keys)

  @doc """
  Keeps the mangas of `query` that parody the `:original_series` of the outer
  query.

  ## Examples

      iex> parodies_of_parent(Manga)
      %Ecto.Query{}

  """
  def parodies_of_parent(query), do: adapter().parodies_of_parent(query)

  @doc """
  Makes the next manga id follow `id`, taken by an import.

  ## Examples

      iex> sync_manga_ids(123)
      :ok

  """
  def sync_manga_ids(id), do: adapter().sync_manga_ids(id)

  defp like_pattern(text), do: "%" <> String.replace(text, ~r/[\\%_]/, "\\\\\\0") <> "%"

  defp adapter do
    Application.get_env(:mangalixir, :repo, %{})
    |> Map.get(:dialect, Mangalixir.Dialect.Postgres)
  end
end
