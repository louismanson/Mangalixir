defmodule Mangalixir.AppSettings.AppSetting do
  @moduledoc """
  The global settings of the app. The table holds a single row, so the primary
  key is fixed, and the defaults below apply until the first save.

  `upload_path` is the library folder. Its default comes from the environment
  at runtime, see `Mangalixir.AppSettings.get_settings/0`.
  `pregenerate_thumbnails` makes the thumbnails while importing and scanning,
  see `Mangalixir.Mangas.enqueue_thumbnails/0`, rather than the first time
  each is shown.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias Mangalixir.Library
  alias Mangalixir.MangaFields.MangaField

  @languages ~w(en es pt_BR ko ja zh)
  @themes ~w(system light dark)
  @reader_directions ~w(rtl ltr)
  @reader_page_modes ~w(single double)
  @fields ~w(adult_mode adult_logo show_adult_alert adult_alert_fallback_url blacklisted_tags default_language
             default_theme public_library show_continue_reading show_series show_parodies mangas_per_page
             reader_direction reader_page_mode upload_path pregenerate_thumbnails library_scan_enabled
             library_scan_interval_minutes metadata_fetch_enabled metadata_providers)a
  @metadata_providers ~w(ehentai nhentai anilist mangadex bangumi)

  @primary_key {:id, :integer, autogenerate: false, default: 1}
  @timestamps_opts [type: :utc_datetime]

  schema "app_settings" do
    field :adult_mode, :boolean, default: false
    field :adult_logo, :boolean, default: false
    field :show_adult_alert, :boolean, default: true

    field :adult_alert_fallback_url, :string, default: "https://www.google.com"
    field :blacklisted_tags, {:array, :string}, default: []
    field :default_language, :string, default: Application.compile_env!(:gettext, :default_locale)
    field :default_theme, :string, default: "system"
    field :public_library, :boolean, default: true
    field :show_continue_reading, :boolean, default: true
    field :show_series, :boolean, default: true
    field :show_parodies, :boolean, default: true
    field :mangas_per_page, :integer, default: 60
    field :reader_direction, :string, default: "rtl"
    field :reader_page_mode, :string, default: "single"

    field :upload_path, :string
    field :pregenerate_thumbnails, :boolean, default: false

    field :library_scan_enabled, :boolean, default: true
    field :library_scan_interval_minutes, :integer, default: 60

    field :metadata_fetch_enabled, :boolean, default: true
    field :metadata_providers, {:array, :string}, default: @metadata_providers

    timestamps()
  end

  @doc """
  The languages the app can be shown in.

  ## Examples

      iex> languages()
      ["en", "es", "pt_BR", "ko", "ja", "zh"]

  """
  def languages, do: @languages

  @doc """
  The themes a visitor can start with.

  ## Examples

      iex> themes()
      ["system", "light", "dark"]

  """
  def themes, do: @themes

  @doc """
  The directions the reader can turn pages in.

  ## Examples

      iex> reader_directions()
      ["rtl", "ltr"]

  """
  def reader_directions, do: @reader_directions

  @doc """
  How many pages the reader shows at once.

  ## Examples

      iex> reader_page_modes()
      ["single", "double"]

  """
  def reader_page_modes, do: @reader_page_modes

  @doc """
  The names of the metadata providers the app can search.

  ## Examples

      iex> metadata_providers()
      ["ehentai", "nhentai", "anilist", "mangadex", "bangumi"]

  """
  def metadata_providers, do: @metadata_providers

  @doc """
  The changeset of the settings form. A blank field is an error rather than
  a silent return to its default, and "google.com" is read as
  "https://google.com".

  ## Examples

      iex> changeset(%AppSetting{upload_path: "/library"}, %{mangas_per_page: 24}).valid?
      true

      iex> changeset(%AppSetting{upload_path: "/library"}, %{mangas_per_page: ""}).valid?
      false

  """
  def changeset(app_setting, attrs) do
    app_setting
    |> cast(attrs, @fields, empty_values: [])
    |> update_change(:blacklisted_tags, &normalize_tags/1)
    |> update_change(:metadata_providers, &Enum.reject(&1, fn name -> name == "" end))
    |> validate_subset(:metadata_providers, @metadata_providers)
    |> update_change(:upload_path, &normalize_path/1)
    |> update_change(:adult_alert_fallback_url, &normalize_url/1)
    |> validate_required(@fields)
    |> validate_inclusion(:default_language, @languages)
    |> validate_inclusion(:default_theme, @themes)
    |> validate_inclusion(:reader_direction, @reader_directions)
    |> validate_inclusion(:reader_page_mode, @reader_page_modes)
    |> validate_number(:mangas_per_page,
      greater_than_or_equal_to: 1,
      less_than_or_equal_to: 200
    )
    |> validate_number(:library_scan_interval_minutes,
      greater_than_or_equal_to: 5,
      less_than_or_equal_to: 1440
    )
    |> validate_length(:upload_path, max: 255)
    |> validate_change(:upload_path, &validate_path/2)
    |> validate_length(:adult_alert_fallback_url, max: 255)
    |> validate_change(:adult_alert_fallback_url, &validate_url/2)
  end

  defp normalize_tags(nil), do: nil

  defp normalize_tags(tags) do
    tags
    |> Enum.map(&MangaField.normalize_name/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  defp normalize_path(nil), do: nil

  defp normalize_path(path) do
    path
    |> String.trim()
    |> blank_to_nil()
  end

  defp normalize_url(nil), do: nil

  defp normalize_url(url) do
    url
    |> String.trim()
    |> blank_to_nil()
    |> with_scheme()
  end

  defp with_scheme(nil), do: nil

  defp with_scheme(url) do
    url
    |> String.contains?("://")
    |> put_scheme(url)
  end

  defp put_scheme(true = _scheme?, url), do: url
  defp put_scheme(false = _scheme?, url), do: "https://" <> url

  defp validate_url(field, url) do
    url
    |> URI.new()
    |> url_errors(field)
  end

  defp url_errors({:ok, %URI{scheme: scheme, host: host}}, _field)
       when scheme in ["http", "https"] and host not in [nil, ""],
       do: []

  defp url_errors(_uri, field), do: [{field, "must be a valid web address"}]

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(path), do: path

  defp validate_path(field, path) do
    path_errors(field, path, String.contains?(path, "\0") or ".." in Path.split(path))
  end

  defp path_errors(field, _path, true = _unsafe?),
    do: [{field, "must be a valid path without parent directories"}]

  defp path_errors(field, path, false = _unsafe?) do
    case Library.check_folder(path) do
      :ok -> []
      {:error, message} -> [{field, message}]
    end
  end
end
