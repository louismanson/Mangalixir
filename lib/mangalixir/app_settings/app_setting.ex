defmodule Mangalixir.AppSettings.AppSetting do
  @moduledoc """
  The global settings of the app. The table holds a single row, so the primary
  key is fixed, and the defaults below apply until the first save.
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
             reader_direction reader_page_mode upload_path library_scan_enabled
             library_scan_interval_minutes metadata_fetch_enabled metadata_providers)a
  @metadata_providers ~w(ehentai nhentai anilist mangadex bangumi)

  @primary_key {:id, :integer, autogenerate: false, default: 1}
  @timestamps_opts [type: :utc_datetime]

  schema "app_settings" do
    field :adult_mode, :boolean, default: false
    field :adult_logo, :boolean, default: false
    field :show_adult_alert, :boolean, default: true
    # Where the adult content alert sends visitors who don't confirm they are adults.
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
    # The library folder. Its default comes from the environment at runtime, see
    # `Mangalixir.AppSettings.get_settings/0`.
    field :upload_path, :string
    # How often the app looks for folders dropped in the library.
    field :library_scan_enabled, :boolean, default: true
    field :library_scan_interval_minutes, :integer, default: 60
    # Whether the app looks up the metadata of scanned folders, and where.
    field :metadata_fetch_enabled, :boolean, default: true
    field :metadata_providers, {:array, :string}, default: @metadata_providers

    timestamps()
  end

  def languages, do: @languages
  def themes, do: @themes
  def reader_directions, do: @reader_directions
  def reader_page_modes, do: @reader_page_modes
  def metadata_providers, do: @metadata_providers

  def changeset(app_setting, attrs) do
    app_setting
    # Without `empty_values: []`, a blank field would silently go back to its default.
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

  # Takes "google.com" as "https://google.com", as the browser address bar would.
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

  # Another scheme, such as ftp://, stays as is for `validate_url/2` to reject.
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

  # `validate_required` only sees nil as missing, because `cast` has no empty values.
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
