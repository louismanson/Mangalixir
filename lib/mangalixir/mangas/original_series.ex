defmodule Mangalixir.Mangas.OriginalSeries do
  @moduledoc """
  A base original work (e.g. Naruto) whose official chapters are uploaded as
  mangas. Mangas that parody it list its `name`, or one of its
  `alternative_names`, in `Manga.series`.

  `alternative_names` are other names the work goes by, such as
  "kanojo_okarishimasu" for "rent-a-girlfriend". `language` is the language
  of the official chapters, and changing it changes theirs.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.Library
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Mangas.CoverUploads
  alias Mangalixir.Mangas.Manga

  @statuses ["ongoing", "finished"]
  @timestamps_opts [type: :utc_datetime]

  schema "original_series" do
    field :name, :string
    field :display_title, :string
    field :alternative_names, {:array, :string}, default: []
    field :author, :string
    field :status, :string, default: "ongoing"
    field :language, :string
    field :description, :string
    field :cover, :string
    field :cover_file, :any, virtual: true
    field :metadata_provider, :string
    field :metadata_provider_id, :string
    field :metadata_status, :string
    field :metadata_checked_at, :utc_datetime

    field :chapter_count, :integer, virtual: true, default: 0
    field :novel_count, :integer, virtual: true, default: 0
    field :parody_count, :integer, virtual: true, default: 0
    field :latest_chapter_at, :naive_datetime, virtual: true

    has_many :chapters, Manga

    timestamps()
  end

  @doc """
  The statuses of a series.

  ## Examples

      iex> statuses()
      ["ongoing", "finished"]

  """
  def statuses, do: @statuses

  @doc """
  The changeset of the series form. The display title defaults to the name,
  and an alternative name equal to the name is dropped.

  ## Examples

      iex> changeset(%OriginalSeries{}, %{name: "One Piece"}).changes
      %{name: "one_piece", display_title: "One Piece"}

      iex> changeset(%OriginalSeries{}, %{name: ""}).valid?
      false

  """
  def changeset(original_series, attrs) do
    original_series
    |> cast(attrs, [
      :name,
      :display_title,
      :alternative_names,
      :author,
      :status,
      :language,
      :description,
      :cover,
      :cover_file
    ])
    |> update_change(:name, &normalize_name/1)
    |> update_change(:alternative_names, &normalize_names/1)
    |> drop_own_name_from_alternatives()
    |> validate_required([:name, :status])
    |> validate_length(:name, max: 120)
    |> validate_length(:display_title, max: 160)
    |> validate_change(:alternative_names, &validate_alternative_names/2)
    |> validate_length(:author, max: 120)
    |> validate_inclusion(:status, @statuses)
    |> validate_change(:cover_file, &validate_cover_file/2)
    |> maybe_put_default_display_title()
    |> unique_constraint(:name)
  end

  @doc """
  Sets the external metadata provider of the series and the state of its
  search. Only internal callers use it, never the params of a request.

  ## Examples

      iex> metadata_changeset(%OriginalSeries{}, %{metadata_status: "matched"}).valid?
      true

      iex> metadata_changeset(%OriginalSeries{}, %{metadata_status: "lost"}).valid?
      false

  """
  def metadata_changeset(original_series, attrs) do
    original_series
    |> cast(attrs, [
      :metadata_provider,
      :metadata_provider_id,
      :metadata_status,
      :metadata_checked_at
    ])
    |> validate_inclusion(:metadata_status, Manga.metadata_statuses())
  end

  defp validate_cover_file(:cover_file, upload) do
    upload
    |> CoverUploads.image?()
    |> cover_file_errors()
  end

  defp cover_file_errors(true), do: []

  defp cover_file_errors(false),
    do: [cover_file: "must be a JPG, PNG, GIF, WebP or AVIF image"]

  defp maybe_put_default_display_title(changeset) do
    case {get_field(changeset, :display_title), get_field(changeset, :name)} do
      {display_title, name} when display_title in [nil, ""] and is_binary(name) ->
        put_change(changeset, :display_title, default_display_title(name))

      _display_title_present_or_no_name ->
        changeset
    end
  end

  defp default_display_title(name) do
    name
    |> String.replace("_", " ")
    |> String.split(~r/\s+/, trim: true)
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  @doc """
  The folder of the series in the library, relative to its root, named after
  its display title: its cover and the chapters uploaded to it live there.

  ## Examples

      iex> folder_path(%OriginalSeries{name: "one_piece", display_title: "One Piece"})
      "series/One Piece"

  """
  def folder_path(%__MODULE__{display_title: title, name: name}),
    do: Path.join("series", Library.folder_name(folder_title(title, name)))

  defp folder_title(title, name) when title in [nil, ""], do: name
  defp folder_title(title, _name), do: title

  @doc """
  The form series names are stored in, see `MangaField.normalize_name/1`.

  ## Examples

      iex> normalize_name("One Piece")
      "one_piece"

  """
  def normalize_name(name), do: MangaField.normalize_name(name)

  defp normalize_names(names) do
    names
    |> Enum.map(&normalize_name/1)
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.uniq_by(&MangaField.match_key/1)
  end

  defp drop_own_name_from_alternatives(changeset) do
    alternative_names = get_field(changeset, :alternative_names) || []

    changeset
    |> get_field(:name)
    |> MangaField.match_key()
    |> then(fn own_key ->
      Enum.reject(alternative_names, &(MangaField.match_key(&1) == own_key))
    end)
    |> put_alternative_names(alternative_names, changeset)
  end

  defp put_alternative_names(names, names, changeset), do: changeset

  defp put_alternative_names(names, _previous_names, changeset),
    do: put_change(changeset, :alternative_names, names)

  defp validate_alternative_names(:alternative_names, names) do
    names
    |> Enum.any?(&(String.length(&1) > 120))
    |> alternative_names_errors()
  end

  defp alternative_names_errors(false), do: []

  defp alternative_names_errors(true),
    do: [alternative_names: "should be at most 120 character(s) each"]

  @doc """
  Every name a parody may list in `Manga.series` to belong to the series:
  its name first, then its alternative names.

  ## Examples

      iex> series_names(%OriginalSeries{name: "rent-a-girlfriend", alternative_names: ["kanojo_okarishimasu"]})
      ["rent-a-girlfriend", "kanojo_okarishimasu"]

  """
  def series_names(%__MODULE__{name: name, alternative_names: alternative_names}),
    do: Enum.uniq([name | alternative_names || []])

  @doc """
  The ways a folder or a chapter may write the series name: its display
  title, then its name and alternative names with spaces.

  ## Examples

      iex> title_names(%OriginalSeries{name: "one_piece", display_title: "One Piece"})
      ["One Piece", "one piece"]

  """
  def title_names(%__MODULE__{display_title: display_title} = original_series) do
    original_series
    |> series_names()
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&String.replace(&1, "_", " "))
    |> then(&[display_title | &1])
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.uniq()
  end

  @doc """
  Artist names credited on the official chapters: the comma separated `author`,
  normalized like artist manga fields.

  ## Examples

      iex> artist_names(%OriginalSeries{author: "Oda Eiichiro, Boichi"})
      ["oda_eiichiro", "boichi"]

      iex> artist_names(%OriginalSeries{author: nil})
      []

  """
  def artist_names(%__MODULE__{author: author}) when is_binary(author) do
    author
    |> String.split(",")
    |> Enum.map(&MangaField.normalize_name/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  def artist_names(_original_series), do: []
end
