defmodule MangalixirWeb.SettingsAssigns do
  @moduledoc """
  Reads the app settings the pages use into assigns, once per browser request:

    * `:adult_mode` uses the adult wording, such as doujinshi for parodies.
    * `:brand` is the artwork: `:cheeky` with adult mode and the adult logo on,
      else `:standard`.
    * `:show_parodies` and `:show_series` are false when the parodies or the
      original series are hidden. Without series, their chapters are listed as
      plain mangas.
    * `:show_ebooks` is false when the library has no ebooks to list.
    * `:show_continue_reading` is false when continue reading is hidden.
    * `:public_library` is false when the library needs an account, see
      `MangalixirWeb.UserAuth.require_library_access/2`.
    * `:mangas_per_page` is how many mangas a library page lists.
    * `:reader_direction` is `"rtl"` or `"ltr"`, and `:reader_page_mode` is
      `"single"` or `"double"`.
    * `:blacklisted_tags` are the tags whose mangas stay out of the library.
    * `:adult_alert` is true until the visitor confirms they are an adult, see
      `MangalixirWeb.AdultAlertController`. `:adult_alert_fallback_url` is where
      it sends those who don't, and `:adult_alert_return_to` those who do.
  """
  @behaviour Plug

  import Plug.Conn

  alias Mangalixir.AppSettings
  alias Mangalixir.Mangas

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
    |> assign(:show_ebooks, show_ebooks?(settings))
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

  @doc """
  Whether the ebooks page has something to list with the settings.

  ## Examples

      iex> show_ebooks?(%AppSetting{show_parodies: true, blacklisted_tags: []})
      true

  """
  def show_ebooks?(%{show_parodies: show_parodies, blacklisted_tags: tags}),
    do: Mangas.any_ebooks?(include_parodies: show_parodies, exclude_tags: tags)

  defp adult_alert?(%{adult_mode: true, show_adult_alert: true}, %{@accepted_cookie => "accepted"}),
       do: false

  defp adult_alert?(%{adult_mode: true, show_adult_alert: true}, _cookies), do: true
  defp adult_alert?(_settings, _cookies), do: false

  defp return_to(%{method: "GET"} = conn), do: Phoenix.Controller.current_path(conn)
  defp return_to(_conn), do: "/"
end
