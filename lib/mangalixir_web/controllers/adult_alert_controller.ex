defmodule MangalixirWeb.AdultAlertController do
  @moduledoc """
  Remembers that the visitor confirmed they are an adult, so the adult content
  alert of `MangalixirWeb.Layouts.adult_alert/1` stops showing on this browser.
  Visitors who don't confirm follow a link to the fallback address instead.
  """
  use MangalixirWeb, :controller

  alias MangalixirWeb.SettingsAssigns

  @max_age 60 * 60 * 24 * 365

  @doc ~S"""
  Remembers the answer for a year and goes back to `return_to`, a path on
  this site only, so the form can't send visitors elsewhere.

  ## Examples

      POST /adult-alert

  """
  def accept(conn, params) do
    conn
    |> put_resp_cookie(SettingsAssigns.accepted_cookie(), "accepted",
      max_age: @max_age,
      same_site: "Lax",
      http_only: true
    )
    |> redirect(to: return_to(params["return_to"]))
  end

  defp return_to("//" <> _rest), do: ~p"/"
  defp return_to("/\\" <> _rest), do: ~p"/"
  defp return_to("/" <> _rest = path), do: path
  defp return_to(_path), do: ~p"/"
end
