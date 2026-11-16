defmodule MangalixirWeb.UserRegistrationController do
  @moduledoc """
  Registration by email; the account is confirmed with a magic link.
  """

  use MangalixirWeb, :controller

  alias Mangalixir.Accounts
  alias Mangalixir.Accounts.User

  import Phoenix.Component, only: [to_form: 2]

  @doc ~S"""
  The registration page.

  ## Examples

      GET /users/register

  """
  def new(conn, _params) do
    changeset = Accounts.change_user_email(%User{})
    render(conn, :new, form: to_form(changeset, as: :user))
  end

  @doc ~S"""
  Registers a user and sends the link that confirms the account.

  ## Examples

      POST /users/register

  """
  def create(conn, %{"user" => user_params}) do
    case Accounts.register_user(user_params) do
      {:ok, user} ->
        {:ok, _} =
          Accounts.deliver_login_instructions(
            user,
            &url(~p"/users/log-in/#{&1}")
          )

        conn
        |> put_flash(
          :info,
          gettext(
            "An email was sent to %{email}, please access it to confirm your account.",
            email: user.email
          )
        )
        |> redirect(to: ~p"/users/log-in")

      {:error, %Ecto.Changeset{} = changeset} ->
        render(conn, :new, form: to_form(changeset, as: :user))
    end
  end
end
