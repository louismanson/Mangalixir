defmodule MangalixirWeb.MangaComponents do
  @moduledoc """
  Shared components for browsing and reading mangas.
  """
  use Phoenix.Component
  use Gettext, backend: MangalixirWeb.Gettext

  import MangalixirWeb.CoreComponents

  use MangalixirWeb, :verified_routes

  attr :query, :string, default: ""
  attr :searching, :boolean, default: false
  attr :suggestions, :list, default: []

  def manga_search(assigns) do
    ~H"""
    <div
      id="manga-search-panel"
      data-manga-search-autocomplete
      data-manga-search-suggestions={Jason.encode!(@suggestions)}
      class="relative max-w-xl"
    >
      <.form for={%{}} id="manga-search-form" action={~p"/"} method="get" role="search">
        <.icon
          name="hero-magnifying-glass"
          class="pointer-events-none absolute top-1/2 left-3.5 z-10 size-5 -translate-y-1/2 text-fg-faint"
        />
        <label for="manga-search-input" class="sr-only">{gettext("Search the library")}</label>
        <input
          id="manga-search-input"
          name="q"
          type="search"
          value={@query}
          placeholder={gettext("Search titles, artists, tags…")}
          autocomplete="off"
          data-manga-search-input
          aria-controls="manga-search-options"
          class={["field-input rounded-full pl-11", @searching && "pr-12"]}
        />
        <a
          :if={@searching}
          id="manga-search-clear"
          href={~p"/"}
          class="absolute top-1/2 right-1.5 grid size-8 -translate-y-1/2 place-items-center rounded-full text-fg-soft transition-colors hover:bg-surface-3 hover:text-fg"
          aria-label={gettext("Clear search")}
        >
          <.icon name="hero-x-mark" class="size-4" />
        </a>
        <button id="manga-search-submit" type="submit" class="sr-only">
          {gettext("Search")}
        </button>
      </.form>
      <div
        id="manga-search-options"
        data-manga-search-options
        role="listbox"
        hidden
        class="absolute right-0 left-0 z-40 mt-2 max-h-80 overflow-y-auto rounded-xl bg-surface-2 p-1.5 shadow-[0_24px_48px_-16px_rgb(0_0_0/0.7)]"
      >
      </div>
    </div>
    """
  end
end
