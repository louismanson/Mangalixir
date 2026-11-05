defmodule MangalixirWeb.BrandComponents do
  @moduledoc """
  Mangalixir brand marks.

  The artwork is exported to `priv/static/images/brand` from the brand studio
  kept in `docs/brand/mangalixir-brand.html`, which also holds the other
  logo proposals.
  """
  use Phoenix.Component

  use MangalixirWeb, :verified_routes

  embed_templates "brand_components/*"

  @doc """
  Renders the horizontal logo: isotype plus wordmark.
  """
  attr :class, :any, default: "h-9 w-auto"
  attr :rest, :global

  def brand_logo(assigns)
end
