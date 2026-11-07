defmodule MangalixirWeb.AdultMode do
  @moduledoc """
  Reads the adult settings of each browser request into two assigns:

    * `:adult_mode` is true while adult mode is on, so the templates can use
      the adult wording, such as doujin for parodies.
    * `:brand` picks the artwork: `:cheeky`, from
      `priv/static/images/brand/cheeky`, when adult mode and the adult logo are
      both on, `:standard` otherwise.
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
  end

  defp brand(%{adult_mode: true, adult_logo: true}), do: :cheeky
  defp brand(_settings), do: :standard
end
