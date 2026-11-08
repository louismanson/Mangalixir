defmodule MangalixirWeb.SettingsAssigns do
  @moduledoc """
  Reads the app settings that change the page chrome into assigns, once per
  browser request:

    * `:adult_mode` is true while adult mode is on, so the templates can use
      the adult wording, such as doujinshi for parodies.
    * `:brand` picks the artwork: `:cheeky`, from
      `priv/static/images/brand/cheeky`, when adult mode and the adult logo are
      both on, `:standard` otherwise.
    * `:show_parodies` is false when the parodies are turned off, which hides
      them from the navbar, the original series and the mangas.
  """
  @behaviour Plug

  import Plug.Conn

  alias Mangalixir.AppSettings

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    settings = AppSettings.get_settings()

    conn
    |> assign(:adult_mode, settings.adult_mode)
    |> assign(:brand, brand(settings))
    |> assign(:show_parodies, settings.show_parodies)
  end

  defp brand(%{adult_mode: true, adult_logo: true}), do: :cheeky
  defp brand(_settings), do: :standard
end
