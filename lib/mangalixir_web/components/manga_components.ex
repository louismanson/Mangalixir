defmodule MangalixirWeb.MangaComponents do
  @moduledoc """
  Components shared by the library pages.
  """
  use Phoenix.Component
  use Gettext, backend: MangalixirWeb.Gettext

  import MangalixirWeb.CoreComponents

  use MangalixirWeb, :verified_routes

  embed_templates "manga_components/*"

  @doc """
  The library search box, which suggests catalog values as the user types.
  `manga_search_autocomplete.js` fetches them on the first focus and manages
  the list, so LiveViews leave the box alone.

  ## Examples

      <.manga_search query={@search_query} />

  """
  attr :query, :string, default: ""

  def manga_search(assigns)
end
