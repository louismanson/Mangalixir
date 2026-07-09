defmodule HitoFak.MangaFields.MangaField do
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
    |> update_change(:name, &trim_name/1)
    |> validate_required([:kind, :name])
    |> validate_inclusion(:kind, @kinds)
    |> validate_length(:name, max: 120)
    |> unique_constraint([:kind, :name])
  end

  defp trim_name(name) when is_binary(name), do: String.trim(name)
  defp trim_name(name), do: name
end
