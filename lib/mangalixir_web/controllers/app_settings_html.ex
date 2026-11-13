defmodule MangalixirWeb.AppSettingsHTML do
  use MangalixirWeb, :html

  alias Mangalixir.AppSettings
  alias Mangalixir.MetadataProviders
  alias MangalixirWeb.Locale
  alias MangalixirWeb.PageHTML
  alias Phoenix.HTML.Form

  embed_templates "app_settings_html/*"
  embed_templates "app_settings_html/components/*"

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :description, :string, required: true
  slot :inner_block, required: true

  def settings_section(assigns)

  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true
  attr :hint, :string, required: true

  def setting_switch(assigns)

  @doc """
  A checkbox for each metadata provider, grouped by what it identifies.
  """
  attr :id, :string, required: true
  attr :field, Phoenix.HTML.FormField, required: true
  attr :label, :string, required: true

  def metadata_provider_checks(assigns) do
    assigns
    |> assign(:groups, [
      {gettext("Mangas"), provider_options(:manga)},
      {gettext("Original series"), provider_options(:series)}
    ])
    |> metadata_provider_list()
  end

  defp provider_options(kind) do
    MetadataProviders.all()
    |> Enum.filter(&(&1.kind() == kind))
    |> Enum.map(&{&1.name(), &1.label()})
  end

  @doc """
  One of the logos the adult logo switch picks between. It lights up while the
  switch inside the enclosing `group/logo` matches it, so the choice shows
  before saving.
  """
  attr :id, :string, required: true
  attr :brand, :atom, required: true, values: MangalixirWeb.BrandComponents.brands()
  attr :label, :string, required: true

  def logo_preview(assigns)

  # The saved value, or the one just posted when the form comes back with errors.
  defp adult_mode_on?(form),
    do: Form.normalize_value("checkbox", form[:adult_mode].value)

  defp parodies_setting_hint(true),
    do: gettext("Shows the doujinshi in the navbar, in each original series and in each manga.")

  defp parodies_setting_hint(false),
    do: gettext("Shows the parodies in the navbar, in each original series and in each manga.")

  defp library_folder_hint(true = _locked?),
    do:
      gettext(
        "Set by the LIBRARY_PATH variable, usually in the docker-compose. Change it there and restart the app to use another folder."
      )

  defp library_folder_hint(false = _locked?),
    do:
      gettext(
        "The absolute path of a folder on the server. Saving another folder moves the library there."
      )

  defp language_options do
    Enum.map(Locale.locales(), fn {code, name} -> {name, code} end)
  end

  defp theme_options do
    Enum.map(AppSettings.themes(), &{theme_label(&1), &1})
  end

  defp theme_label("system"), do: gettext("Follow the device")
  defp theme_label("light"), do: gettext("Light")
  defp theme_label("dark"), do: gettext("Dark")

  defp reader_direction_options do
    Enum.map(AppSettings.reader_directions(), &{reader_direction_label(&1), &1})
  end

  defp reader_direction_label("rtl"), do: gettext("Right to left")
  defp reader_direction_label("ltr"), do: gettext("Left to right")

  defp reader_page_mode_options do
    Enum.map(AppSettings.reader_page_modes(), &{reader_page_mode_label(&1), &1})
  end

  defp reader_page_mode_label("single"), do: gettext("One page")
  defp reader_page_mode_label("double"), do: gettext("Two pages")

  # Keeps tags that left the catalog, so saving the form doesn't drop them.
  defp blacklisted_tag_options(catalog_tags, blacklisted_tags) do
    blacklisted_tags
    |> List.wrap()
    |> Enum.reject(&(&1 == ""))
    |> Enum.concat(catalog_tags)
    |> Enum.uniq()
    |> Enum.sort()
    |> Enum.map(&{tag_option_label(&1), &1})
  end

  defp tag_option_label(name) do
    name
    |> PageHTML.tag_gender()
    |> PageHTML.tag_gender_icon()
    |> then(&"#{PageHTML.tag_label(name)} #{&1}")
    |> String.trim()
  end
end
