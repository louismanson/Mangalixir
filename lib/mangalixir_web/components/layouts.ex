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

      <Layouts.app flash={@flash} current_scope={@current_scope} active="library">
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :chrome, :atom, default: :site, values: [:site, :admin, :auth, :none]
  attr :active, :string, default: nil, doc: "the navigation entry to mark as current"

  slot :inner_block, required: true
  slot :actions, doc: "extra controls at the right end of the top bar"
  slot :search, doc: "replaces the default search field in the top bar"

  def app(%{chrome: :none} = assigns) do
    ~H"""
    {render_slot(@inner_block)}
    <.flash_group flash={@flash} />
    """
  end

  def app(%{chrome: :auth} = assigns) do
    ~H"""
    <main class="grid min-h-dvh place-items-center px-4 py-10">
      <div class="w-full max-w-md">
        <a href={~p"/"} class="group mb-8 flex justify-center">
          <.brand_logo class="h-11 w-auto" />
        </a>
        <div class="panel p-6 sm:p-8">{render_slot(@inner_block)}</div>
      </div>
    </main>
    <.flash_group flash={@flash} />
    """
  end

  def app(%{chrome: :admin} = assigns) do
    ~H"""
    <.navbar current_scope={@current_scope} admin_current />
    <div class="flex min-h-[calc(100dvh-4rem)]">
      <aside class="sidebar hidden lg:flex" aria-label={gettext("Admin")}>
        <nav class="grid gap-0.5">
          <p class="nav-group-label">{gettext("Admin")}</p>
          <.nav_item
            :for={{key, label, icon, path} <- admin_items()}
            href={path}
            icon={icon}
            current={@active == key}
          >
            {label}
          </.nav_item>
        </nav>

        <div :if={@current_scope} class="mt-auto grid gap-0.5">
          <p class="nav-group-label truncate">{@current_scope.user.email}</p>
          <.nav_item id="admin-settings-link" href={~p"/users/settings"} icon="hero-cog-6-tooth">
            {gettext("Settings")}
          </.nav_item>
          <.link
            id="admin-log-out-link"
            href={~p"/users/log-out"}
            method="delete"
            class="nav-item"
          >
            <.icon name="hero-arrow-right-start-on-rectangle" class="nav-icon size-5" />
            {gettext("Log out")}
          </.link>
        </div>
      </aside>

      <div class="min-w-0 flex-1 pb-16">
        <header class="topbar page flex min-h-16 flex-wrap items-center gap-2 py-3">
          <nav class="flex flex-wrap items-center gap-1 lg:hidden" aria-label={gettext("Admin")}>
            <a
              :for={{key, label, _icon, path} <- admin_items()}
              href={path}
              class="navbar-link"
              aria-current={@active == key && "page"}
            >
              {label}
            </a>
            <a href={~p"/"} class="navbar-link">{gettext("Library")}</a>
          </nav>
          <div class="ml-auto flex shrink-0 items-center gap-2">
            {render_slot(@actions)}
            <.link
              :if={@current_scope}
              id="admin-log-out-link-compact"
              href={~p"/users/log-out"}
              method="delete"
              class="btn btn-ghost btn-sm lg:hidden"
            >
              {gettext("Log out")}
            </.link>
          </div>
        </header>

        {render_slot(@inner_block)}
      </div>
    </div>
    <.flash_group flash={@flash} />
    """
  end

  def app(assigns) do
    ~H"""
    <div class="flex min-h-dvh flex-col">
      <.navbar
        current_scope={@current_scope}
        active={@active}
        search={@search}
        actions={@actions}
        admin_current={false}
      />

      <div class="flex-1 pt-6 pb-16">
        {render_slot(@inner_block)}
      </div>

      <.site_footer />
    </div>
    <.flash_group flash={@flash} />
    """
  end

  defp site_footer(assigns) do
    ~H"""
    <footer id="site-footer" class="site-footer">
      <%!-- The navbar already holds navigation and public pages carry no session controls --%>
      <div class="page flex items-center gap-4 py-4">
        <a href={~p"/"} class="group inline-flex shrink-0" aria-label={gettext("Mangalixir home")}>
          <.brand_logo class="h-5 w-auto" />
        </a>

        <div class="ml-auto flex items-center gap-4 text-[0.8125rem] text-fg-faint">
          <p>© {Date.utc_today().year} Mangalixir</p>
          <a href="#" class="footer-top" aria-label={gettext("Back to top")}>
            <.icon name="hero-arrow-up" class="size-4" />
          </a>
        </div>
      </div>
    </footer>
    """
  end

  attr :current_scope, :map, default: nil
  attr :active, :string, default: nil
  attr :search, :list, default: []
  attr :actions, :list, default: []
  attr :admin_current, :boolean, default: false

  defp navbar(assigns) do
    ~H"""
    <header class="navbar">
      <%!-- On phones: logo and search share the first row, links scroll sideways below --%>
      <nav
        class="page flex flex-wrap items-center gap-x-3 gap-y-1 pt-2 lg:min-h-16 lg:gap-x-6 lg:py-3"
        aria-label={gettext("Main")}
      >
        <a href={~p"/"} class="group flex shrink-0 items-center">
          <.brand_logo class="h-6 w-auto sm:h-7 lg:h-8" />
        </a>

        <div class="navbar-scroll order-last flex items-center gap-0.5 lg:order-none lg:flex-wrap">
          <a
            :for={{key, label, path} <- browse_items()}
            id={if key == "tag", do: "tags-link"}
            href={path}
            class="navbar-link"
            aria-current={@active == key && "page"}
          >
            {label}
          </a>
          <a
            :for={{key, label, path} <- more_items()}
            href={path}
            class="navbar-link lg:hidden"
            aria-current={@active == key && "page"}
          >
            {label}
          </a>
          <details class="relative hidden lg:block" data-nav-more>
            <summary class={[
              "navbar-link cursor-pointer list-none gap-1 [&::-webkit-details-marker]:hidden",
              @active in ["character", "language", "type"] && "bg-surface-2 text-fg"
            ]}>
              {gettext("More")} <.icon name="hero-chevron-down" class="size-4" />
            </summary>
            <div class="absolute top-full left-0 z-40 mt-1 grid w-48 gap-0.5 rounded-xl bg-surface p-1.5 shadow-[0_16px_40px_-12px_rgb(21_23_28/0.25)]">
              <a
                :for={{key, label, path} <- more_items()}
                href={path}
                class="navbar-link"
                aria-current={@active == key && "page"}
              >
                {label}
              </a>
            </div>
          </details>
        </div>

        <div class="flex min-w-0 flex-1 items-center justify-end gap-2 lg:ml-auto">
          <div class="w-full max-w-sm">
            <%= if @search != [] do %>
              {render_slot(@search)}
            <% else %>
              <.global_search />
            <% end %>
          </div>
          {render_slot(@actions)}
          <a
            :if={Scope.admin?(@current_scope)}
            id={if !@admin_current, do: "admin-link"}
            href={~p"/admin"}
            class={[
              "btn btn-sm shrink-0",
              if(@admin_current, do: "btn-primary", else: "btn-secondary")
            ]}
          >
            <.icon name="hero-squares-2x2" class="size-4" />
            <span class="sr-only sm:not-sr-only">{gettext("Admin")}</span>
          </a>
        </div>
      </nav>
    </header>
    """
  end

  attr :href, :string, required: true
  attr :icon, :string, required: true
  attr :current, :boolean, default: false
  attr :id, :string, default: nil
  slot :inner_block, required: true

  defp nav_item(assigns) do
    ~H"""
    <a id={@id} href={@href} class="nav-item" aria-current={@current && "page"}>
      <.icon name={@icon} class="nav-icon size-5" />
      {render_slot(@inner_block)}
    </a>
    """
  end

  defp global_search(assigns) do
    ~H"""
    <form id="global-search-form" action={~p"/"} method="get" role="search" class="relative max-w-xl">
      <.icon
        name="hero-magnifying-glass"
        class="pointer-events-none absolute top-1/2 left-3.5 size-5 -translate-y-1/2 text-fg-faint"
      />
      <label for="global-search-input" class="sr-only">{gettext("Search the library")}</label>
      <input
        id="global-search-input"
        name="q"
        type="search"
        placeholder={gettext("Search titles, artists, tags…")}
        autocomplete="off"
        class="field-input rounded-full pl-11"
      />
    </form>
    """
  end

  defp browse_items do
    [
      {"library", gettext("Library"), ~p"/"},
      {"original_series", gettext("Original series"), ~p"/original-series"},
      {"series", gettext("Series"), ~p"/series"},
      {"artist", gettext("Artists"), ~p"/artists"},
      {"circle", gettext("Circles"), ~p"/circles"},
      {"tag", gettext("Tags"), ~p"/tags"}
    ]
  end

  defp more_items do
    [
      {"character", gettext("Characters"), ~p"/characters"},
      {"language", gettext("Languages"), ~p"/languages"},
      {"type", gettext("Types"), ~p"/types"}
    ]
  end

  defp admin_items do
    [
      {"library", gettext("Dashboard"), "hero-squares-2x2", ~p"/admin"},
      {"upload", gettext("Upload"), "hero-arrow-up-tray", ~p"/admin/mangas/new"},
      {"import", gettext("Bulk import"), "hero-folder-arrow-down", ~p"/admin/mangas/import"},
      {"fields", gettext("Lists"), "hero-list-bullet", ~p"/admin/manga-fields"},
      {"original_series", gettext("Original series"), "hero-book-open",
       ~p"/admin/original-series"}
    ]
  end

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
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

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
end
