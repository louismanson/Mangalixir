defmodule Mangalixir.Mangas.Manga do
  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Mangas.OriginalSeries

  @timestamps_opts [type: :utc_datetime]

  # Values the source metadata uses to say "this is not a parody".
  @non_parody_values ["original", "n/a"]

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
    # Names of the original series this manga parodies (the "Series" metadata).
    field :series, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []
    field :title, :string
    field :type, :string

    # Where the pages live, relative to the library root, and a fingerprint of
    # them. The app sets these itself, so `changeset/2` never casts them.
    field :source_path, :string
    field :content_signature, :string
    field :metadata_provider, :string
    field :metadata_provider_id, :string
    field :metadata_status, :string
    field :metadata_checked_at, :utc_datetime

    # Set only when this manga is an official chapter of an original series.
    belongs_to :original_series, OriginalSeries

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
      :series,
      :characters,
      :original_series_id,
      :finished
    ])
    |> update_change(:series, &normalize_series/1)
    |> validate_required([:title])
    |> validate_length(:title, max: 160)
    |> validate_length(:alternative_title, max: 160)
    |> validate_number(:chapter_number, greater_than_or_equal_to: 0)
    |> validate_chapter_requires_original_series()
    |> foreign_key_constraint(:original_series_id)
    |> check_constraint(:chapter_number,
      name: :chapter_number_requires_original_series,
      message: "requires an original series"
    )
    |> unique_constraint(:chapter_number,
      name: :mangas_original_series_chapter_language_index,
      message: "already exists for this series and language"
    )
  end

  @doc """
  Sets the fields the app tracks about the folder of the pages. Only internal
  callers use it, never the params of a request.
  """
  def source_changeset(manga, attrs) do
    manga
    |> cast(attrs, [
      :source_path,
      :content_signature,
      :metadata_provider,
      :metadata_provider_id,
      :metadata_status,
      :metadata_checked_at
    ])
    |> validate_inclusion(:metadata_status, metadata_statuses())
    |> unique_constraint(:source_path)
  end

  @doc """
  The states of the search for external metadata.
  """
  def metadata_statuses, do: ~w(pending matched unmatched unavailable)

  @doc """
  The folder of the pages, relative to the library root. Mangas saved before
  the app tracked it keep their pages in `mangas/<id>`.
  """
  def source_path(%__MODULE__{source_path: path}) when is_binary(path), do: path
  def source_path(%__MODULE__{id: id}), do: "mangas/#{id}"

  @doc """
  True when the pages live in a folder the admin dropped in the library, and
  not in one the app made for an upload.
  """
  def scanned?(%__MODULE__{id: id} = manga), do: source_path(manga) != "mangas/#{id}"

  @doc """
  Removes the original series name from `series`, however it is written, so
  an official chapter is never listed as a parody of its own original series.
  """
  def reject_own_series(changeset, nil), do: changeset

  def reject_own_series(changeset, original_series_name) do
    own_key = MangaField.match_key(original_series_name)

    changeset
    |> get_field(:series)
    |> List.wrap()
    |> Enum.reject(&(MangaField.match_key(&1) == own_key))
    |> then(&put_change(changeset, :series, &1))
  end

  def normalize_series(values) when is_list(values) do
    values
    |> Enum.map(&MangaField.normalize_name/1)
    |> Enum.reject(&(&1 in ["" | @non_parody_values]))
    |> Enum.uniq()
  end

  def normalize_series(_values), do: []

  defp validate_chapter_requires_original_series(changeset) do
    case {get_field(changeset, :chapter_number), get_field(changeset, :original_series_id)} do
      {chapter_number, nil} when not is_nil(chapter_number) ->
        add_error(changeset, :chapter_number, "requires an original series")

      _chapter_with_series_or_no_chapter ->
        changeset
    end
  end

  @doc """
  Title given to an official chapter uploaded without one: the original
  series title followed by the chapter number, e.g. "Naruto 5".
  """
  def default_chapter_title(%OriginalSeries{} = original_series, %Decimal{} = chapter_number) do
    "#{series_title(original_series)} #{chapter_number_text(chapter_number)}"
  end

  @doc """
  The title the default chapter titles start with: the display title of the
  series, or else its name.
  """
  def series_title(%OriginalSeries{display_title: title}) when title not in [nil, ""], do: title
  def series_title(%OriginalSeries{name: name}), do: name

  defp chapter_number_text(chapter_number) do
    chapter_number
    |> Decimal.normalize()
    |> Decimal.to_string(:normal)
  end

  def original_chapter?(%__MODULE__{original_series_id: id}) when not is_nil(id), do: true
  def original_chapter?(_), do: false

  def parody?(%__MODULE__{series: [_ | _]}), do: true
  def parody?(_), do: false
end
