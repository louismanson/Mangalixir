defmodule Mangalixir.Mangas.Manga do
  @moduledoc """
  A manga: an official chapter of an original series, a parody of the
  original series named in `series`, or a work of its own.

  The app sets `source_path`, where the pages live relative to the library
  root, and `content_signature`, a fingerprint of them, so `changeset/2`
  never casts them. It also sets `format`: the `files` of `"images"` are the
  pages, and the ones of an `"ebook"`, such as a light novel, are the sections
  of its text, with the `cover` apart.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.Library
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Mangas.OriginalSeries

  @timestamps_opts [type: :utc_datetime]

  @non_parody_values ["original", "n/a"]

  @title_max_length 500

  @formats ~w(images ebook)

  schema "mangas" do
    field :alternative_title, :string
    field :artists, {:array, :string}, default: []
    field :characters, {:array, :string}, default: []
    field :circle, :string
    field :chapter_number, :decimal
    field :description, :string
    field :files, {:array, :string}, default: []
    field :format, :string, default: "images"
    field :cover, :string
    field :finished, :boolean, default: false
    field :language, :string
    field :series, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []
    field :title, :string
    field :type, :string

    field :source_path, :string
    field :content_signature, :string
    field :metadata_provider, :string
    field :metadata_provider_id, :string
    field :metadata_status, :string
    field :metadata_checked_at, :utc_datetime

    belongs_to :original_series, OriginalSeries

    timestamps()
  end

  @doc """
  The changeset of the manga form. A chapter number needs an original series.

  ## Examples

      iex> changeset(%Manga{}, %{title: "Naruto 5"}).valid?
      true

      iex> changeset(%Manga{}, %{title: "Naruto 5", chapter_number: 5}).valid?
      false

  """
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
    |> validate_length(:title, max: @title_max_length)
    |> validate_length(:alternative_title, max: @title_max_length)
    |> validate_number(:chapter_number, greater_than_or_equal_to: 0)
    |> validate_chapter_requires_original_series()
    |> foreign_key_constraint(:original_series_id)
    |> check_constraint(:chapter_number,
      name: :chapter_number_requires_original_series,
      message: "requires an original series"
    )
    |> unique_chapter_number()
  end

  defp unique_chapter_number(changeset) do
    unique_constraint(changeset, :chapter_number,
      name: :mangas_original_series_chapter_language_index,
      message: "already exists for this series and language"
    )
  end

  @doc """
  The most characters a title or an alternative title can have.

  ## Examples

      iex> title_max_length()
      500

  """
  def title_max_length, do: @title_max_length

  @doc """
  Sets the fields the app tracks about the folder of the pages. Only internal
  callers use it, never the params of a request.

  ## Examples

      iex> source_changeset(%Manga{}, %{source_path: "Naruto/Chapter 5"}).valid?
      true

      iex> source_changeset(%Manga{}, %{metadata_status: "lost"}).valid?
      false

  """
  def source_changeset(manga, attrs) do
    manga
    |> cast(attrs, [
      :source_path,
      :format,
      :cover,
      :content_signature,
      :metadata_provider,
      :metadata_provider_id,
      :metadata_status,
      :metadata_checked_at
    ])
    |> validate_inclusion(:metadata_status, metadata_statuses())
    |> validate_inclusion(:format, @formats)
    |> unique_constraint(:source_path)
    |> unique_chapter_number()
  end

  @doc """
  The states of the search for external metadata.

  ## Examples

      iex> metadata_statuses()
      ["pending", "matched", "unmatched", "unavailable"]

  """
  def metadata_statuses, do: ~w(pending matched unmatched unavailable)

  @doc """
  The folder or file of the pages, relative to the library root. Mangas
  uploaded before the app tracked it keep their pages in `mangas/<id>`. It is
  nil for a manga without pages.

  ## Examples

      iex> source_path(%Manga{id: 12, source_path: "Naruto/Chapter 5"})
      "Naruto/Chapter 5"

      iex> source_path(%Manga{id: 12, files: ["/uploads/mangas/12/0001.png"]})
      "mangas/12"

  """
  def source_path(%__MODULE__{source_path: path}) when is_binary(path), do: path
  def source_path(%__MODULE__{id: id, files: [_ | _]}), do: "mangas/#{id}"
  def source_path(%__MODULE__{}), do: nil

  @doc """
  True when the pages live in a folder the admin dropped in the library, out
  of the sections the app keeps its uploads in (see `Mangalixir.Library`).
  An upload can replace the pages of the others.

  ## Examples

      iex> scanned?(%Manga{id: 12, source_path: "Naruto/Chapter 5"})
      true

      iex> scanned?(%Manga{id: 12, source_path: "series/Naruto/Chapter 5"})
      false

  """
  def scanned?(%__MODULE__{} = manga) do
    manga
    |> source_path()
    |> scanned_path?()
  end

  defp scanned_path?(nil), do: false
  defp scanned_path?(path), do: hd(Path.split(path)) not in Library.sections()

  @doc """
  True for a manga of text, such as a light novel, read by sections.

  ## Examples

      iex> ebook?(%Manga{format: "ebook"})
      true

      iex> ebook?(%Manga{format: "images"})
      false

  """
  def ebook?(%__MODULE__{format: "ebook"}), do: true
  def ebook?(_manga), do: false

  @doc """
  The URL of the cover: the one of an ebook, or the first page. Nil without
  any.

  ## Examples

      iex> cover(%Manga{files: ["/uploads/mangas/12/0001.jpg"]})
      "/uploads/mangas/12/0001.jpg"

      iex> cover(%Manga{format: "ebook", cover: "/uploads/mangas/12.epub/cover.jpg"})
      "/uploads/mangas/12.epub/cover.jpg"

  """
  def cover(%__MODULE__{format: "ebook", cover: cover}), do: cover
  def cover(%__MODULE__{files: files}), do: List.first(files)

  @doc """
  Removes the original series name from `series`, however it is written, so
  an official chapter is never listed as a parody of its own original series.

  ## Examples

      iex> changeset = Ecto.Changeset.change(%Manga{}, series: ["Naruto", "bleach"])
      iex> reject_own_series(changeset, "naruto").changes.series
      ["bleach"]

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

  @doc """
  The series names as they are stored, without the values the source
  metadata uses to say "this is not a parody".

  ## Examples

      iex> normalize_series(["Rent a Girlfriend", "Original", "N/A"])
      ["rent_a_girlfriend"]

      iex> normalize_series(nil)
      []

  """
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
  series title followed by the chapter number.

  ## Examples

      iex> default_chapter_title(%OriginalSeries{name: "naruto", display_title: "Naruto"}, Decimal.new("5.0"))
      "Naruto 5"

  """
  def default_chapter_title(%OriginalSeries{} = original_series, %Decimal{} = chapter_number) do
    "#{series_title(original_series)} #{chapter_number_text(chapter_number)}"
  end

  @doc """
  The title the default chapter titles start with: the display title of the
  series, or else its name.

  ## Examples

      iex> series_title(%OriginalSeries{name: "naruto", display_title: "Naruto"})
      "Naruto"

      iex> series_title(%OriginalSeries{name: "naruto"})
      "naruto"

  """
  def series_title(%OriginalSeries{display_title: title}) when title not in [nil, ""], do: title
  def series_title(%OriginalSeries{name: name}), do: name

  defp chapter_number_text(chapter_number) do
    chapter_number
    |> Decimal.normalize()
    |> Decimal.to_string(:normal)
  end

  @doc """
  True for an official chapter of an original series.

  ## Examples

      iex> original_chapter?(%Manga{original_series_id: 3})
      true

      iex> original_chapter?(%Manga{})
      false

  """
  def original_chapter?(%__MODULE__{original_series_id: id}) when not is_nil(id), do: true
  def original_chapter?(_), do: false

  @doc """
  True for a manga that names the series it parodies.

  ## Examples

      iex> parody?(%Manga{series: ["naruto"]})
      true

      iex> parody?(%Manga{series: []})
      false

  """
  def parody?(%__MODULE__{series: [_ | _]}), do: true
  def parody?(_), do: false
end
