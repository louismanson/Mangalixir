defmodule Mangalixir.Mangas.Series do
  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.Mangas.Manga

  @timestamps_opts [type: :utc_datetime]

  schema "series" do
    field :name, :string
    field :display_title, :string
    field :author, :string
    field :status, :string, default: "ongoing"
    field :description, :string
    field :cover, :string

    has_many :mangas, Manga

    timestamps()
  end

  def changeset(series, attrs) do
    series
    |> cast(attrs, [:name, :display_title, :author, :status, :description, :cover])
    |> validate_required([:name])
    |> validate_length(:name, max: 120)
    |> validate_length(:display_title, max: 160)
    |> validate_length(:author, max: 120)
    |> validate_inclusion(:status, ["ongoing", "finished"])
    |> update_change(:name, &normalize_name/1)
    |> maybe_put_default_display_title()
    |> unique_constraint(:name)
  end

  defp maybe_put_default_display_title(changeset) do
    case get_field(changeset, :display_title) do
      val when val in [nil, ""] ->
        if name = get_field(changeset, :name) do
          put_change(changeset, :display_title, default_display_title(name))
        else
          changeset
        end

      _present ->
        changeset
    end
  end

  defp default_display_title(name) when is_binary(name) do
    name
    |> String.replace("_", " ")
    |> String.split(~r/\s+/, trim: true)
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp default_display_title(_name), do: nil

  def normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.replace(~r/\s+/, "_")
    |> String.downcase()
  end

  def normalize_name(name), do: name
end
