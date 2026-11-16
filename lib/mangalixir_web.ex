defmodule MangalixirWeb do
  @moduledoc """
  What every controller, LiveView and component of the app uses.

  ## Examples

      use MangalixirWeb, :controller
      use MangalixirWeb, :html

  """

  @doc """
  The folders and files of `priv/static` served at the root.

  ## Examples

      iex> static_paths()
      ["assets", "fonts", "images", "favicon.ico", "robots.txt", "site.webmanifest", "sw.js"]

  """
  def static_paths,
    do: ~w(assets fonts images favicon.ico robots.txt site.webmanifest sw.js)

  @doc """
  What the router uses, see `__using__/1`.

  ## Examples

      use MangalixirWeb, :router

  """
  def router do
    quote do
      use Phoenix.Router, helpers: false

      import Plug.Conn
      import Phoenix.Controller
      import Phoenix.LiveView.Router
    end
  end

  @doc """
  What a channel uses, see `__using__/1`.

  ## Examples

      use MangalixirWeb, :channel

  """
  def channel do
    quote do
      use Phoenix.Channel
    end
  end

  @doc """
  What a controller uses, see `__using__/1`.

  ## Examples

      use MangalixirWeb, :controller

  """
  def controller do
    quote do
      use Phoenix.Controller, formats: [:html, :json]

      use Gettext, backend: MangalixirWeb.Gettext

      import Plug.Conn

      unquote(verified_routes())
    end
  end

  @doc """
  What a LiveView uses, see `__using__/1`.

  ## Examples

      use MangalixirWeb, :live_view

  """
  def live_view do
    quote do
      use Phoenix.LiveView

      unquote(html_helpers())
    end
  end

  @doc """
  What a LiveComponent uses, see `__using__/1`.

  ## Examples

      use MangalixirWeb, :live_component

  """
  def live_component do
    quote do
      use Phoenix.LiveComponent

      unquote(html_helpers())
    end
  end

  @doc """
  What an HTML module of components and templates uses, see `__using__/1`.

  ## Examples

      use MangalixirWeb, :html

  """
  def html do
    quote do
      use Phoenix.Component

      import Phoenix.Controller,
        only: [get_csrf_token: 0, view_module: 1, view_template: 1]

      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      use Gettext, backend: MangalixirWeb.Gettext

      import Phoenix.HTML
      import MangalixirWeb.CoreComponents
      import MangalixirWeb.MangaComponents
      import MangalixirWeb.BrandComponents

      alias MangalixirWeb.Layouts
      alias Phoenix.LiveView.JS

      unquote(verified_routes())
    end
  end

  @doc """
  The `~p` sigil, checked against the router.

  ## Examples

      use MangalixirWeb, :verified_routes

  """
  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: MangalixirWeb.Endpoint,
        router: MangalixirWeb.Router,
        statics: MangalixirWeb.static_paths()
    end
  end

  @doc """
  Brings in what a module of the given kind uses.

  ## Examples

      use MangalixirWeb, :live_view

  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
