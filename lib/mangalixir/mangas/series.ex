defmodule Mangalixir.Mangas.Series do
  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.Mangas.Manga

  @timestamps_opts [type: :utc_datetime]

  schema "series" do
    field :name, :string
    field :description, :string

    has_many :mangas, Manga

    timestamps()
  end

  def changeset(series, attrs) do
    series
    |> cast(attrs, [:name, :description])
    |> validate_required([:name])
    |> validate_length(:name, max: 120)
    |> update_change(:name, &normalize_name/1)
    |> unique_constraint(:name)
  end

  def normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.replace(~r/\s+/, "_")
    |> String.downcase()
  end

  def normalize_name(name), do: name
end
