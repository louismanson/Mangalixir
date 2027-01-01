defmodule Mangalixir.Repo do
  @moduledoc """
  The database of the app. Each call goes to the repository of the settings, or
  to `Mangalixir.PostgresRepo` without any:

      config :mangalixir, :repo, %{adapter: Mangalixir.PostgresRepo}

  """

  @doc """
  Every row of `query`.

  ## Examples

      iex> all(Manga)
      [%Manga{}, ...]

  """
  def all(query, opts \\ []), do: adapter().all(query, opts)

  @doc """
  Every row that matches `clauses`.

  ## Examples

      iex> all_by(UserToken, user_id: 1)
      [%UserToken{}, ...]

  """
  def all_by(queryable, clauses, opts \\ []), do: adapter().all_by(queryable, clauses, opts)

  @doc """
  The only row of `query`, or nil.

  ## Examples

      iex> one(AppSetting)
      %AppSetting{}

  """
  def one(query, opts \\ []), do: adapter().one(query, opts)

  @doc """
  The only row of `query`. Raises without one.

  ## Examples

      iex> one!(AppSetting)
      %AppSetting{}

  """
  def one!(query, opts \\ []), do: adapter().one!(query, opts)

  @doc """
  The row with `id`, or nil.

  ## Examples

      iex> get(Manga, 12)
      %Manga{id: 12}

  """
  def get(queryable, id, opts \\ []), do: adapter().get(queryable, id, opts)

  @doc """
  The row with `id`. Raises when it is missing.

  ## Examples

      iex> get!(Manga, 12)
      %Manga{id: 12}

  """
  def get!(queryable, id, opts \\ []), do: adapter().get!(queryable, id, opts)

  @doc """
  The row that matches `clauses`, or nil.

  ## Examples

      iex> get_by(User, email: "ana@example.com")
      %User{}

  """
  def get_by(queryable, clauses, opts \\ []), do: adapter().get_by(queryable, clauses, opts)

  @doc """
  The row that matches `clauses`. Raises when it is missing.

  ## Examples

      iex> get_by!(User, email: "ana@example.com")
      %User{}

  """
  def get_by!(queryable, clauses, opts \\ []), do: adapter().get_by!(queryable, clauses, opts)

  @doc """
  The current row of `struct`. Raises when it is gone.

  ## Examples

      iex> reload!(manga)
      %Manga{}

  """
  def reload!(struct, opts \\ []), do: adapter().reload!(struct, opts)

  @doc """
  Whether `query` has any row.

  ## Examples

      iex> exists?(Manga)
      true

  """
  def exists?(query, opts \\ []), do: adapter().exists?(query, opts)

  @doc """
  Calculates `aggregate` over `query`.

  ## Examples

      iex> aggregate(Manga, :count)
      42

  """
  def aggregate(query, aggregate, opts \\ []), do: adapter().aggregate(query, aggregate, opts)

  @doc """
  Inserts a struct or changeset.

  ## Examples

      iex> insert(changeset)
      {:ok, %Manga{}}

  """
  def insert(struct, opts \\ []), do: adapter().insert(struct, opts)

  @doc """
  Inserts a struct or changeset. Raises when it is invalid.

  ## Examples

      iex> insert!(changeset)
      %Manga{}

  """
  def insert!(struct, opts \\ []), do: adapter().insert!(struct, opts)

  @doc """
  Updates the row of a changeset.

  ## Examples

      iex> update(changeset)
      {:ok, %Manga{}}

  """
  def update(changeset, opts \\ []), do: adapter().update(changeset, opts)

  @doc """
  Updates the row of a changeset. Raises when it is invalid.

  ## Examples

      iex> update!(changeset)
      %Manga{}

  """
  def update!(changeset, opts \\ []), do: adapter().update!(changeset, opts)

  @doc """
  Inserts the changeset, or updates its row when it was loaded.

  ## Examples

      iex> insert_or_update(changeset)
      {:ok, %AppSetting{}}

  """
  def insert_or_update(changeset, opts \\ []), do: adapter().insert_or_update(changeset, opts)

  @doc """
  Same as `insert_or_update/2`. Raises when it is invalid.

  ## Examples

      iex> insert_or_update!(changeset)
      %User{}

  """
  def insert_or_update!(changeset, opts \\ []), do: adapter().insert_or_update!(changeset, opts)

  @doc """
  Deletes the row of a struct or changeset.

  ## Examples

      iex> delete(manga)
      {:ok, %Manga{}}

  """
  def delete(struct, opts \\ []), do: adapter().delete(struct, opts)

  @doc """
  Deletes the row of a struct or changeset. Raises when it can't.

  ## Examples

      iex> delete!(token)
      %UserToken{}

  """
  def delete!(struct, opts \\ []), do: adapter().delete!(struct, opts)

  @doc """
  Inserts many rows at once.

  ## Examples

      iex> insert_all(MangaField, rows)
      {12, nil}

  """
  def insert_all(schema, entries, opts \\ []), do: adapter().insert_all(schema, entries, opts)

  @doc """
  Updates every row of `query`.

  ## Examples

      iex> update_all(Manga, set: [finished: true])
      {42, nil}

  """
  def update_all(query, updates, opts \\ []), do: adapter().update_all(query, updates, opts)

  @doc """
  Deletes every row of `query`.

  ## Examples

      iex> delete_all(UserToken)
      {3, nil}

  """
  def delete_all(query, opts \\ []), do: adapter().delete_all(query, opts)

  @doc """
  Runs `fun` in a transaction, rolled back when it returns an error.

  ## Examples

      iex> transact(fn -> {:ok, 1} end)
      {:ok, 1}

  """
  def transact(fun, opts \\ []), do: adapter().transact(fun, opts)

  @doc """
  Runs a function or an `Ecto.Multi` in a transaction.

  ## Examples

      iex> transaction(fn -> 1 end)
      {:ok, 1}

  """
  def transaction(fun_or_multi, opts \\ []), do: adapter().transaction(fun_or_multi, opts)

  @doc """
  Runs `sql` as it is.

  ## Examples

      iex> query!("SELECT 1", [])
      %{rows: [[1]]}

  """
  def query!(sql, params \\ [], opts \\ []), do: adapter().query!(sql, params, opts)

  @doc """
  Undoes the transaction in progress, which returns `{:error, value}`.

  ## Examples

      iex> transaction(fn -> rollback(:taken) end)
      {:error, :taken}

  """
  def rollback(value), do: adapter().rollback(value)

  defp adapter do
    Application.get_env(:mangalixir, :repo, %{})
    |> Map.get(:adapter, Mangalixir.PostgresRepo)
  end
end
