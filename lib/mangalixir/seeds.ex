defmodule Mangalixir.Seeds do
  @moduledoc """
  The seed data of the app: the default catalog values and the admin. Running
  it again duplicates nothing.

      mix run priv/repo/seeds.exs

  """

  alias Mangalixir.Accounts.User
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Repo

  @artists []

  @tags %{
    general: [
      "action",
      "adventure",
      "comedy",
      "drama",
      "fantasy",
      "romance",
      "sci-fi",
      "slice of life"
    ],
    female: [
      "glasses"
    ],
    male: [
      "glasses"
    ]
  }

  @circles []

  @types [
    "manga",
    "light novel",
    "ebook",
    "artist cg",
    "game cg",
    "western"
  ]

  @languages [
    "english",
    "español"
  ]

  @characters []

  @manga_fields %{
    "artist" => @artists,
    "tag" => @tags,
    "circle" => @circles,
    "type" => @types,
    "language" => @languages,
    "character" => @characters
  }

  @doc """
  Seeds the catalog values and the admin.

  ## Examples

      iex> seed!()
      %{manga_fields: %{requested: 17, inserted: 17}, admin_user: %User{role: :admin}}

  """
  def seed! do
    %{
      manga_fields: seed_manga_fields!(),
      admin_user: seed_admin_user!()
    }
  end

  @doc """
  Seeds a database that has no users yet, as the Docker image does on every
  start. Once the app is installed its data is left alone: a restart doesn't
  put back the admin password or the catalog values an admin deleted.

  ## Examples

      iex> seed_new_install!()
      :already_installed

  """
  def seed_new_install! do
    User
    |> Repo.exists?()
    |> seed_new_install!()
  end

  defp seed_new_install!(true = _installed?), do: :already_installed
  defp seed_new_install!(false = _installed?), do: seed!()

  @doc """
  Creates or updates the admin from `MANGALIXIR_ADMIN_EMAIL` and
  `MANGALIXIR_ADMIN_PASSWORD`, or does nothing without them.

  ## Examples

      iex> seed_admin_user!()
      %User{role: :admin}

  """
  def seed_admin_user! do
    with email when is_binary(email) <- System.get_env("MANGALIXIR_ADMIN_EMAIL"),
         password when is_binary(password) <- System.get_env("MANGALIXIR_ADMIN_PASSWORD") do
      now = DateTime.utc_now(:second)
      user = Repo.get_by(User, email: email) || %User{}

      user
      |> User.email_changeset(%{email: email}, validate_unique: is_nil(user.id))
      |> Ecto.Changeset.change(role: :admin, confirmed_at: now)
      |> User.password_changeset(%{password: password})
      |> Repo.insert_or_update!()
    else
      _missing_admin_config -> nil
    end
  end

  @doc """
  Adds the default catalog values that are missing.

  ## Examples

      iex> seed_manga_fields!()
      %{requested: 16, inserted: 0}

  """
  def seed_manga_fields! do
    rows = manga_field_rows()

    {inserted_count, _rows} =
      Repo.insert_all(MangaField, rows,
        on_conflict: :nothing,
        conflict_target: [:kind, :name]
      )

    %{requested: length(rows), inserted: inserted_count}
  end

  @doc """
  The default catalog values by kind.

  ## Examples

      iex> manga_field_values()["type"]
      ["manga", "artist cg", "game cg", "western"]

  """
  def manga_field_values, do: @manga_fields

  defp manga_field_rows do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    valid_kinds = MangaField.kinds()

    @manga_fields
    |> Enum.flat_map(fn {kind, names} ->
      kind
      |> ensure_valid_kind!(valid_kinds)
      |> manga_field_names(names)
      |> normalize_names()
      |> Enum.map(fn name ->
        %{
          kind: kind,
          name: name,
          inserted_at: now,
          updated_at: now
        }
      end)
    end)
  end

  defp ensure_valid_kind!(kind, valid_kinds) do
    valid_kinds
    |> Enum.member?(kind)
    |> valid_kind!(kind)
  end

  defp valid_kind!(true = _valid?, kind), do: kind

  defp valid_kind!(false = _valid?, kind),
    do: raise(ArgumentError, "unknown manga field kind #{inspect(kind)}")

  defp normalize_names(names) do
    names
    |> Enum.map(&MangaField.normalize_name/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq_by(&String.downcase/1)
  end

  defp manga_field_names("tag", tags) when is_map(tags) do
    tags
    |> Enum.flat_map(fn
      {:general, names} ->
        names

      {group, names} ->
        Enum.map(names, &"#{group}:#{&1}")
    end)
  end

  defp manga_field_names(_kind, names), do: names
end
