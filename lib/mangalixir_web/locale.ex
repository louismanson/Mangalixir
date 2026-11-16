defmodule MangalixirWeb.Locale do
  @moduledoc """
  Picks the language of each browser request.

  `?locale=<code>` selects a language and remembers it in a cookie, so the next
  pages keep it without the parameter. Without a valid parameter the cookie
  decides, and without a valid cookie the default locale applies.

  The cookie lives apart from the session because logging in or out clears the
  session, and the language should survive both.
  """
  @behaviour Plug

  import Phoenix.Controller, only: [current_path: 2]
  import Plug.Conn

  @cookie "_mangalixir_locale"
  @cookie_options [max_age: 60 * 60 * 24 * 365, same_site: "Lax", http_only: true]
  @default_locale Application.compile_env!(:gettext, :default_locale)

  @locales [
    {"en", "English"},
    {"es", "Español"},
    {"pt_BR", "Português"},
    {"ko", "한국어"},
    {"ja", "日本語"},
    {"zh", "简体中文"}
  ]
  @codes Enum.map(@locales, &elem(&1, 0))

  @doc """
  The supported locales as `{code, name}`, each name written in its own language.

  ## Examples

      iex> locales() |> Enum.take(2)
      [{"en", "English"}, {"es", "Español"}]

  """
  def locales, do: @locales

  @doc """
  The BCP 47 tag of a locale for `lang` attributes.

  ## Examples

      iex> html_lang("pt_BR")
      "pt-BR"

  """
  def html_lang(locale), do: String.replace(locale, "_", "-")

  @doc """
  The session of a `live_session`: the language picked for the request, for
  `MangalixirWeb.LiveLayoutAssigns` to apply in the LiveView process.

  ## Examples

      live_session :admin, session: {MangalixirWeb.Locale, :live_session, []} do
        ...
      end

  """
  def live_session(conn), do: %{"locale" => current_locale(fetch_cookies(conn))}

  @doc """
  Applies `locale` in the current process and returns the language options of
  the account menu. In a LiveView each option links to the same page. An
  unknown locale falls back to the default one.

  ## Examples

      iex> put_live_locale("es") |> Enum.find(& &1.current)
      %{code: "es", lang: "es", name: "Español", path: "?locale=es", current: true}

  """
  def put_live_locale(locale) when locale in @codes do
    Gettext.put_locale(MangalixirWeb.Gettext, locale)

    Enum.map(@locales, fn {code, name} ->
      %{
        code: code,
        lang: html_lang(code),
        name: name,
        path: "?" <> URI.encode_query(%{"locale" => code}),
        current: code == locale
      }
    end)
  end

  def put_live_locale(_locale), do: put_live_locale(@default_locale)

  @doc """
  Takes no options.

  ## Examples

      iex> init([])
      []

  """
  @impl Plug
  def init(opts), do: opts

  @doc """
  Applies the language of the request and assigns `:locale_options`, the
  language links of the account menu. After a form post, which may have no
  GET route, the links go home.

  ## Examples

      plug MangalixirWeb.Locale

  """
  @impl Plug
  def call(conn, _opts) do
    conn
    |> fetch_cookies()
    |> remember_requested_locale()
    |> then(&apply_locale(&1, current_locale(&1)))
  end

  defp remember_requested_locale(%{query_params: %{"locale" => locale}} = conn)
       when locale in @codes do
    put_resp_cookie(conn, @cookie, locale, @cookie_options)
  end

  defp remember_requested_locale(conn), do: conn

  defp current_locale(%{cookies: %{@cookie => locale}}) when locale in @codes, do: locale
  defp current_locale(_conn), do: @default_locale

  defp apply_locale(conn, locale) do
    Gettext.put_locale(MangalixirWeb.Gettext, locale)

    assign(conn, :locale_options, Enum.map(@locales, &locale_option(conn, &1, locale)))
  end

  defp locale_option(conn, {code, name}, current) do
    %{
      code: code,
      lang: html_lang(code),
      name: name,
      path: locale_path(conn, code),
      current: code == current
    }
  end

  defp locale_path(%{method: "GET", query_params: query_params} = conn, code) do
    current_path(conn, Map.put(query_params, "locale", code))
  end

  defp locale_path(_conn, code), do: "/?" <> URI.encode_query(%{"locale" => code})
end
