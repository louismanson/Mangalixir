defmodule MangalixirWeb.BrandComponents do
  @moduledoc """
  The Mangalixir logo and brand files, in `priv/static/images/brand`. The
  cheeky set in `priv/static/images/brand/cheeky` replaces them while adult
  mode and the adult logo are on, see `MangalixirWeb.SettingsAssigns`.
  """
  use Phoenix.Component

  use MangalixirWeb, :verified_routes

  embed_templates "brand_components/*"

  @brands [:standard, :cheeky]

  @doc """
  The brands `MangalixirWeb.SettingsAssigns` can pick.

  ## Examples

      iex> brands()
      [:standard, :cheeky]

  """
  def brands, do: @brands

  @doc """
  The horizontal logo: isotype and wordmark.

  ## Examples

      <.brand_logo brand={@brand} class="h-8 w-auto" />

  """
  attr :brand, :atom, required: true, values: @brands
  attr :class, :any, default: "h-9 w-auto"
  attr :rest, :global

  def brand_logo(assigns)

  @doc """
  The path of a brand file. The standard favicon and manifest sit at the root,
  where browsers look for them without a link.

  ## Examples

      iex> brand_asset(:standard, "favicon.ico")
      "/favicon.ico"

      iex> brand_asset(:cheeky, "favicon.svg")
      "/images/brand/cheeky/favicon.svg"

  """
  def brand_asset(:standard, "favicon.ico"), do: ~p"/favicon.ico"
  def brand_asset(:standard, "site.webmanifest"), do: ~p"/site.webmanifest"
  def brand_asset(:standard, file), do: ~p"/images/brand/#{file}"
  def brand_asset(:cheeky, file), do: ~p"/images/brand/cheeky/#{file}"
end
