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
    * `:show_series` is false when the original series are turned off, which
      hides them from the navbar, the library and the manga pages, and lists
      their chapters as plain mangas.
    * `:show_continue_reading` is false when the continue reading section and
      button are turned off.
    * `:public_library` is false when the library needs an account, see
      `MangalixirWeb.UserAuth.require_library_access/2`.
    * `:mangas_per_page` is how many mangas a library page lists.
    * `:reader_direction` is the reading direction of the reader, `"rtl"` or
      `"ltr"`, and `:reader_page_mode` whether it shows one page at a time,
      `"single"`, or two-page spreads, `"double"`.
    * `:blacklisted_tags` are the tags whose mangas stay out of the library,
      the searches and the manga pages.
    * `:adult_alert` is true while the root layout must ask the visitor to
      confirm they are an adult: adult mode and the adult content alert are on,
      and the visitor hasn't accepted yet, see `MangalixirWeb.AdultAlertController`.
      `:adult_alert_fallback_url` is where the alert sends those who don't, and
      `:adult_alert_return_to` the page to come back to after accepting.
  """
  @behaviour Plug

  import Plug.Conn

  alias Mangalixir.AppSettings

  @accepted_cookie "mangalixir_adult_alert"

  @doc """
  The cookie that remembers the visitor accepted the adult content alert.

  ## Examples

      iex> accepted_cookie()
      "mangalixir_adult_alert"

  """
  def accepted_cookie, do: @accepted_cookie

  @doc """
  Takes no options.

  ## Examples

      iex> init([])
      []

  """
  @impl Plug
  def init(opts), do: opts

  @doc """
  Assigns the settings listed in the module doc. After a form post, which
  can't be reloaded with GET, the adult alert returns home.

  ## Examples

      plug MangalixirWeb.SettingsAssigns

  """
  @impl Plug
  def call(conn, _opts) do
    settings = AppSettings.get_settings()
    conn = fetch_cookies(conn)

    conn
    |> assign(:adult_mode, settings.adult_mode)
    |> assign(:brand, brand(settings))
    |> assign(:show_parodies, settings.show_parodies)
    |> assign(:show_series, settings.show_series)
    |> assign(:show_continue_reading, settings.show_continue_reading)
    |> assign(:public_library, settings.public_library)
    |> assign(:mangas_per_page, settings.mangas_per_page)
    |> assign(:reader_direction, settings.reader_direction)
    |> assign(:reader_page_mode, settings.reader_page_mode)
    |> assign(:blacklisted_tags, settings.blacklisted_tags)
    |> assign(:adult_alert, adult_alert?(settings, conn.cookies))
    |> assign(:adult_alert_fallback_url, settings.adult_alert_fallback_url)
    |> assign(:adult_alert_return_to, return_to(conn))
  end

  @doc """
  The brand artwork for the settings.

  ## Examples

      iex> brand(%AppSetting{adult_mode: true, adult_logo: true})
      :cheeky

      iex> brand(%AppSetting{adult_mode: true, adult_logo: false})
      :standard

  """
  def brand(%{adult_mode: true, adult_logo: true}), do: :cheeky
  def brand(_settings), do: :standard

  defp adult_alert?(%{adult_mode: true, show_adult_alert: true}, %{@accepted_cookie => "accepted"}),
       do: false

  defp adult_alert?(%{adult_mode: true, show_adult_alert: true}, _cookies), do: true
  defp adult_alert?(_settings, _cookies), do: false

  defp return_to(%{method: "GET"} = conn), do: Phoenix.Controller.current_path(conn)
  defp return_to(_conn), do: "/"
end
