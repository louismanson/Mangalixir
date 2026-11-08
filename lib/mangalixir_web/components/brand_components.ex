defmodule MangalixirWeb.BrandComponents do
  @moduledoc """
  Mangalixir brand marks.

  The artwork is exported to `priv/static/images/brand` from the brand studio
  kept in `docs/brand/mangalixir-brand.html`, which also holds the other
  logo proposals. The cheeky set in `priv/static/images/brand/cheeky` replaces
  it while adult mode and the adult logo are on, see `MangalixirWeb.SettingsAssigns`.
  """
  use Phoenix.Component

  use MangalixirWeb, :verified_routes

  embed_templates "brand_components/*"

  @brands [:standard, :cheeky]

  @doc """
  The brands `MangalixirWeb.SettingsAssigns` can pick.
  """
  def brands, do: @brands

  @doc """
  Renders the horizontal logo: isotype plus wordmark.
  """
  attr :brand, :atom, required: true, values: @brands
  attr :class, :any, default: "h-9 w-auto"
  attr :rest, :global

  def brand_logo(assigns)

  @doc """
  The path of a brand file. The standard favicon and manifest sit at the root,
  where browsers look for them without a link.
  """
  def brand_asset(:standard, "favicon.ico"), do: ~p"/favicon.ico"
  def brand_asset(:standard, "site.webmanifest"), do: ~p"/site.webmanifest"
  def brand_asset(:standard, file), do: ~p"/images/brand/#{file}"
  def brand_asset(:cheeky, file), do: ~p"/images/brand/cheeky/#{file}"
end
