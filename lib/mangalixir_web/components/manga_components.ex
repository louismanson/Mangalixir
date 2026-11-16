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

  ## Examples

      <.manga_search query={@search_query} suggestions={@manga_field_suggestions} />

  """
  attr :query, :string, default: ""
  attr :suggestions, :list, default: []

  def manga_search(assigns)
end
