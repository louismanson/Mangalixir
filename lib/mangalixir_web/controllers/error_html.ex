defmodule MangalixirWeb.ErrorHTML do
  @moduledoc """
  The plain text error pages of HTML requests.
  """
  use MangalixirWeb, :html

  @doc ~S"""
  The status message of the error template.

  ## Examples

      iex> render("404.html", %{})
      "Not Found"

  """
  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end
end
