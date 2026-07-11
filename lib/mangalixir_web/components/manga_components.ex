defmodule MangalixirWeb.MangaComponents do
  @moduledoc """
  Shared components for browsing and reading mangas.
  """
  use Phoenix.Component
  use Gettext, backend: MangalixirWeb.Gettext

  import MangalixirWeb.CoreComponents

  use MangalixirWeb, :verified_routes

  attr :query, :string, default: ""
  attr :result_count, :integer, required: true
  attr :searching, :boolean, default: false
  attr :suggestions, :list, default: []

  def manga_search(assigns) do
    ~H"""
    <div
      id="manga-search-panel"
      data-manga-search-autocomplete
      data-manga-search-suggestions={Jason.encode!(@suggestions)}
      class="rounded-lg border border-zinc-200 bg-white p-3 shadow-sm transition hover:border-emerald-200 hover:shadow-md sm:p-4"
    >
      <.form
        for={%{}}
        id="manga-search-form"
        action={~p"/"}
        method="get"
        class="flex flex-col gap-3 sm:flex-row sm:items-start"
      >
        <div class="relative min-w-0 flex-1">
          <div class="pointer-events-none absolute left-3 top-3 z-10 text-zinc-400">
            <.icon name="hero-magnifying-glass" class="size-5" />
          </div>
          <.input
            id="manga-search-input"
            name="q"
            type="search"
            value={@query}
            placeholder={gettext("Search by title, artist, circle, tag...")}
            autocomplete="off"
            data-manga-search-input
            aria-controls="manga-search-options"
            class="h-11 w-full rounded-md border border-zinc-300 bg-stone-50 py-2 pl-10 pr-3 text-sm font-medium text-zinc-950 shadow-sm outline-none transition placeholder:text-zinc-400 focus:border-emerald-500 focus:bg-white focus:ring-2 focus:ring-emerald-500/20"
          />
          <div
            id="manga-search-options"
            data-manga-search-options
            role="listbox"
            hidden
            class="absolute left-0 right-0 z-40 mt-1 max-h-72 overflow-y-auto rounded-md border border-zinc-200 bg-white p-1 shadow-lg"
          >
          </div>
        </div>

        <div class="flex gap-2 sm:pt-0">
          <button
            id="manga-search-submit"
            type="submit"
            class="inline-flex h-11 items-center justify-center gap-2 rounded-md bg-zinc-950 px-4 text-sm font-semibold text-white shadow-sm transition hover:-translate-y-0.5 hover:bg-zinc-800 focus:outline-none focus-visible:ring-2 focus-visible:ring-emerald-600 focus-visible:ring-offset-2"
          >
            <.icon name="hero-magnifying-glass" class="size-4" />
            {gettext("Search")}
          </button>

          <a
            :if={@searching}
            id="manga-search-clear"
            href={~p"/"}
            class="inline-flex size-11 items-center justify-center rounded-md border border-zinc-300 bg-white text-zinc-700 shadow-sm transition hover:-translate-y-0.5 hover:border-zinc-400 hover:bg-zinc-100 focus:outline-none focus-visible:ring-2 focus-visible:ring-emerald-600 focus-visible:ring-offset-2"
            aria-label={gettext("Clear search")}
          >
            <.icon name="hero-x-mark" class="size-5" />
          </a>
        </div>
      </.form>

      <div class="flex flex-col gap-2 border-t border-zinc-100 pt-3 text-sm text-zinc-600 sm:flex-row sm:items-center sm:justify-between">
        <p id="manga-search-summary" class="font-medium">
          <%= if @searching do %>
            {ngettext("1 result found", "%{count} results found", @result_count)}
          <% else %>
            {gettext("Search across your full public library.")}
          <% end %>
        </p>
        <p :if={@searching} class="text-zinc-500">
          {gettext("Query: %{query}", query: @query)}
        </p>
      </div>
    </div>
    """
  end
end
