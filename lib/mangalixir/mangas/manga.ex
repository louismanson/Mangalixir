defmodule Mangalixir.Mangas.Manga do
  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.Mangas.Series

  @timestamps_opts [type: :utc_datetime]

  schema "mangas" do
    field :alternative_title, :string
    field :artists, {:array, :string}, default: []
    field :characters, {:array, :string}, default: []
    field :circle, :string
    field :description, :string
    field :files, {:array, :string}, default: []
    field :finished, :boolean, default: false
    field :language, :string
    field :parodys, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []
    field :title, :string
    field :type, :string

    belongs_to :series, Series

    timestamps()
  end

  def changeset(manga, attrs) do
    manga
    |> cast(attrs, [
      :title,
      :alternative_title,
      :artists,
      :description,
      :circle,
      :tags,
      :type,
      :language,
      :files,
      :parodys,
      :characters,
      :series_id,
      :finished
    ])
    |> validate_required([:title])
    |> validate_length(:title, max: 160)
    |> validate_length(:alternative_title, max: 160)
    |> foreign_key_constraint(:series_id)
  end
end
