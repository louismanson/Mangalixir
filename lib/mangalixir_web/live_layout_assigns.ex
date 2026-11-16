defmodule MangalixirWeb.LiveLayoutAssigns do
  @moduledoc """
  LiveView `on_mount` hook with the assigns `MangalixirWeb.Layouts.app/1`
  needs, which the `MangalixirWeb.Locale` and `MangalixirWeb.SettingsAssigns`
  plugs give the controllers: the language, the brand artwork, adult mode and
  whether the parodies and the series show.

  Its `live_session` takes the language from `MangalixirWeb.Locale.live_session/1`.
  """

  import Phoenix.Component, only: [assign: 3]

  alias Mangalixir.AppSettings
  alias MangalixirWeb.Locale
  alias MangalixirWeb.SettingsAssigns

  @doc """
  Assigns the language options, the brand and the settings of the layout.

  ## Examples

      live_session :admin, on_mount: [MangalixirWeb.LiveLayoutAssigns] do
        ...
      end

  """
  def on_mount(:default, _params, session, socket) do
    settings = AppSettings.get_settings()

    socket
    |> assign(:locale_options, Locale.put_live_locale(session["locale"]))
    |> assign(:adult_mode, settings.adult_mode)
    |> assign(:brand, SettingsAssigns.brand(settings))
    |> assign(:show_parodies, settings.show_parodies)
    |> assign(:show_series, settings.show_series)
    |> then(&{:cont, &1})
  end
end
