defmodule MangalixirWeb.MangaComponents do
  @moduledoc """
  Shared components for browsing and reading mangas.
  """
  use Phoenix.Component
  use Gettext, backend: MangalixirWeb.Gettext

  import MangalixirWeb.CoreComponents

  use MangalixirWeb, :verified_routes

  embed_templates "manga_components/*"

  attr :query, :string, default: ""
  attr :suggestions, :list, default: []

  def manga_search(assigns)
end
