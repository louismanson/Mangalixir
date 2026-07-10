defmodule Mangalixir.Mangas.Manga do
  use Ecto.Schema

  import Ecto.Changeset

  @timestamps_opts [type: :utc_datetime]

  schema "mangas" do
    field :artists, {:array, :string}, default: []
    field :characters, {:array, :string}, default: []
    field :circle, :string
    field :description, :string
    field :files, {:array, :string}, default: []
    field :language, :string
    field :parodys, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []
    field :title, :string
    field :type, :string

    timestamps()
  end

  def changeset(manga, attrs) do
    manga
    |> cast(attrs, [
      :title,
      :artists,
      :description,
      :circle,
      :tags,
      :type,
      :language,
      :files,
      :parodys,
      :characters
    ])
    |> validate_required([:title])
    |> validate_length(:title, max: 160)
  end
end
