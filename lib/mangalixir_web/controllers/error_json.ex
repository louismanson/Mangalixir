defmodule MangalixirWeb.ErrorJSON do
  @moduledoc """
  The errors of JSON requests.
  """

  @doc ~S"""
  The status message of the error template, as JSON.

  ## Examples

      iex> render("404.json", %{})
      %{errors: %{detail: "Not Found"}}

  """
  def render(template, _assigns) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end
end
