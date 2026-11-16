defmodule MangalixirWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use MangalixirWeb, :html

  alias Mangalixir.Accounts.Scope

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  `chrome` picks the frame around the page: `:site` renders the public top
  navbar with search, `:admin` the admin sidebar, `:auth` centres the page
  in a card for the account screens and `:none` leaves the page full-bleed,
  as the reader needs.

  ## Examples

      <Layouts.app
        flash={@flash}
        current_scope={@current_scope}
        locale_options={@locale_options}
        brand={@brand}
        adult_mode={@adult_mode}
        show_parodies={@show_parodies}
        show_series={@show_series}
        active="library"
      >
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :locale_options, :list,
    required: true,
    doc: "the languages for the account menu, assigned by `MangalixirWeb.Locale`"

  attr :brand, :atom,
    required: true,
    values: MangalixirWeb.BrandComponents.brands(),
    doc: "the brand artwork, assigned by `MangalixirWeb.SettingsAssigns`"

  attr :adult_mode, :boolean,
    required: true,
    doc: "whether to use the adult wording, assigned by `MangalixirWeb.SettingsAssigns`"

  attr :show_parodies, :boolean,
    required: true,
    doc: "whether the navbar links the parodies, assigned by `MangalixirWeb.SettingsAssigns`"

  attr :show_series, :boolean,
    required: true,
    doc:
      "whether the navbar links the original series, assigned by `MangalixirWeb.SettingsAssigns`"

  attr :chrome, :atom, default: :site, values: [:site, :admin, :auth, :none]
  attr :active, :string, default: nil, doc: "the navigation entry to mark as current"

  slot :inner_block, required: true
  slot :actions, doc: "extra controls at the right end of the top bar"
  slot :search, doc: "replaces the default search field in the top bar"

  def app(%{chrome: :none} = assigns), do: bare_layout(assigns)
  def app(%{chrome: :auth} = assigns), do: auth_layout(assigns)
  def app(%{chrome: :admin} = assigns), do: admin_layout(assigns)
  def app(assigns), do: site_layout(assigns)

  attr :current_scope, :map, default: nil
  attr :locale_options, :list, required: true
  attr :brand, :atom, required: true, values: MangalixirWeb.BrandComponents.brands()
  attr :adult_mode, :boolean, required: true
  attr :show_parodies, :boolean, required: true
  attr :show_series, :boolean, required: true
  attr :active, :string, default: nil
  attr :search, :list, default: []
  attr :actions, :list, default: []
  attr :admin_current, :boolean, default: false
  slot :menu, doc: "a navigation menu toggle placed before the logo"

  def navbar(assigns)

  attr :href, :string, required: true
  attr :icon, :string, required: true
  attr :current, :boolean, default: false
  attr :id, :string, default: nil
  attr :new_tab, :boolean, default: false, doc: "opens the link in a new browser tab"
  slot :inner_block, required: true

  def nav_item(assigns)

  @doc """
  Renders the Gravatar image for an email. A placeholder sits behind the image,
  visible until it loads or if it fails.
  """
  attr :email, :string, required: true
  attr :size, :atom, default: :md, values: [:md, :lg]

  def user_avatar(assigns)

  attr :email, :string, required: true
  attr :locale_options, :list, required: true

  def user_menu(assigns)

  attr :current_scope, :map, default: nil
  attr :locale_options, :list, required: true
  attr :brand, :atom, required: true, values: MangalixirWeb.BrandComponents.brands()

  def site_footer(assigns)

  attr :options, :list, required: true
  attr :id_prefix, :string, required: true

  def locale_links(assigns)

  attr :options, :list, required: true
  attr :class, :string, default: nil

  def current_locale_name(assigns)

  @doc """
  Renders the button that switches between light and dark mode. `theme.js`
  handles the click, and the `dark` variant shows the icon and label for the
  mode it switches to, so the server doesn't need to know the current theme.
  """
  attr :id, :string, required: true
  attr :class, :string, required: true
  attr :icon_class, :string, required: true
  attr :label_class, :string, default: nil

  def theme_toggle(assigns)

  @app_version Mix.Project.config()[:version]

  # The `version` from mix.exs, read at compile time.
  defp app_version, do: @app_version

  # Twice the largest rendered size, for high-density screens.
  defp avatar_pixels(:md), do: 72
  defp avatar_pixels(:lg), do: 192

  defp avatar_size_class(:md), do: "size-9"
  defp avatar_size_class(:lg), do: "size-20 sm:size-24"

  defp gravatar_url(email, pixels) do
    email
    |> String.trim()
    |> String.downcase()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> then(&"https://www.gravatar.com/avatar/#{&1}?s=#{pixels}&d=mp")
  end

  # Adult mode calls the original series "Series" and the series "Doujinshi".
  # The series are the parodied works, so they go away with the parodies.
  defp browse_items(adult_mode, show_parodies, show_series) do
    [
      {"library", gettext("Library"), ~p"/"},
      {"original_series", original_series_label(adult_mode), ~p"/original-series"},
      {"series", series_label(adult_mode), ~p"/series"},
      {"artist", gettext("Artists"), ~p"/artists"},
      {"circle", gettext("Circles"), ~p"/circles"},
      {"tag", gettext("Tags"), ~p"/tags"}
    ]
    |> Enum.reject(&hidden_browse_item?(&1, show_parodies, show_series))
  end

  defp hidden_browse_item?({"series", _label, _path}, false = _show_parodies, _show_series),
    do: true

  defp hidden_browse_item?(
         {"original_series", _label, _path},
         _show_parodies,
         false = _show_series
       ),
       do: true

  defp hidden_browse_item?(_item, _show_parodies, _show_series), do: false

  defp original_series_label(true), do: gettext("Series")
  defp original_series_label(false), do: gettext("Original series")

  defp series_label(true), do: pgettext("plural", "Doujinshi")
  defp series_label(false), do: gettext("Series")

  defp more_items do
    [
      {"character", gettext("Characters"), ~p"/characters"},
      {"language", gettext("Languages"), ~p"/languages"},
      {"type", gettext("Types"), ~p"/types"}
    ]
  end

  defp admin_items(adult_mode) do
    [
      {"library", gettext("Dashboard"), "hero-squares-2x2", ~p"/admin"},
      {"upload", gettext("Upload"), "hero-arrow-up-tray", ~p"/admin/mangas/new"},
      {"import", gettext("Bulk import"), "hero-arrow-up-on-square-stack",
       ~p"/admin/mangas/import"},
      {"library_scan", gettext("Library scan"), "hero-folder-open", ~p"/admin/library"},
      {"jobs", gettext("Background jobs"), "hero-queue-list", ~p"/admin/jobs"},
      {"fields", gettext("Metadata"), "hero-tag", ~p"/admin/manga-fields"},
      {"original_series", original_series_label(adult_mode), "hero-book-open",
       ~p"/admin/original-series"},
      {"settings", gettext("Settings"), "hero-cog-6-tooth", ~p"/admin/settings"}
    ]
  end

  # The Exq dashboard has its own layout, without the admin navigation, so it
  # opens in its own tab and the admin stays where it was.
  defp opens_in_new_tab?("jobs"), do: true
  defp opens_in_new_tab?(_key), do: false

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div
      id={@id}
      aria-live="polite"
      class="pointer-events-none fixed top-4 right-4 z-50 flex w-[calc(100%-2rem)] max-w-sm flex-col gap-2"
    >
      <.flash kind={:info} flash={@flash} data-auto-dismiss="5000" />
      <.flash kind={:error} flash={@flash} data-auto-dismiss="8000" />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Asks the visitor to confirm they are an adult before they see the site,
  while `MangalixirWeb.SettingsAssigns` sets `:adult_alert`.

  The dialog is open in the markup, so it covers the page even before app.js
  runs; app.js then reopens it as a modal, which makes the page behind inert.
  Accepting posts to `MangalixirWeb.AdultAlertController`, declining follows
  the fallback address.
  """
  attr :fallback_url, :string, required: true
  attr :return_to, :string, required: true

  def adult_alert(assigns)
end
