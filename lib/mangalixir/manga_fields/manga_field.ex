defmodule Mangalixir.MangaFields.MangaField do
  use Ecto.Schema

  import Ecto.Changeset

  @kinds ~w(artist tag circle type language character series)
  @timestamps_opts [type: :utc_datetime]

  schema "manga_fields" do
    field :kind, :string
    field :name, :string

    timestamps()
  end

  def kinds, do: @kinds

  def changeset(manga_field, attrs) do
    manga_field
    |> cast(attrs, [:kind, :name])
    |> update_change(:name, &normalize_name/1)
    |> validate_required([:kind, :name])
    |> validate_inclusion(:kind, @kinds)
    |> validate_length(:name, max: 120)
    |> unique_constraint([:kind, :name])
  end

  def normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/\s*:\s*/u, ":")
    |> String.replace(~r/\s+/u, "_")
  end

  def normalize_name(name), do: name
end
