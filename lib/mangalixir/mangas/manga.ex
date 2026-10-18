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
    field :chapter_number, :decimal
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
      :chapter_number,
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
    |> validate_number(:chapter_number, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:series_id)
  end

  def original_chapter?(%__MODULE__{series_id: series_id}) when not is_nil(series_id), do: true
  def original_chapter?(_), do: false

  def parody?(%__MODULE__{series_id: nil, parodys: parodys})
      when is_list(parodys) and parodys != [] do
    normalized = Enum.map(parodys, &String.downcase(to_string(&1)))
    normalized != ["original"]
  end

  def parody?(_), do: false

  def standalone_original?(%__MODULE__{series_id: nil} = manga) do
    not parody?(manga)
  end

  def standalone_original?(_), do: false
end
