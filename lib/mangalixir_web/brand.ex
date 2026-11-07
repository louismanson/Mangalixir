defmodule MangalixirWeb.Brand do
  @moduledoc """
  Picks the brand artwork of each browser request and assigns it as `:brand`.

  With both adult mode and the adult logo on in the app settings the app uses
  the cheeky artwork in `priv/static/images/brand/cheeky`, otherwise the
  standard one.
  """
  @behaviour Plug

  import Plug.Conn

  alias Mangalixir.AppSettings

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    assign(conn, :brand, brand(AppSettings.get_settings()))
  end

  defp brand(%{adult_mode: true, adult_logo: true}), do: :cheeky
  defp brand(_settings), do: :standard
end
