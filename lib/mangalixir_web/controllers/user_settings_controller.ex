defmodule MangalixirWeb.UserSettingsController do
  @moduledoc """
  The account settings: email and password. They need a recent log in.
  """

  use MangalixirWeb, :controller

  alias Mangalixir.Accounts
  alias MangalixirWeb.UserAuth

  import Phoenix.Component, only: [to_form: 1]
  import MangalixirWeb.UserAuth, only: [require_sudo_mode: 2]

  plug :require_sudo_mode
  plug :assign_email_and_password_changesets

  @doc ~S"""
  The account settings page.

  ## Examples

      GET /users/settings

  """
  def edit(conn, _params) do
    render(conn, :edit)
  end

  @doc ~S"""
  Sends the link that confirms a new email, or changes the password and
  logs in again.

  ## Examples

      PUT /users/settings

  """
  def update(conn, %{"action" => "update_email"} = params) do
    %{"user" => user_params} = params
    user = conn.assigns.current_scope.user

    case Accounts.change_user_email(user, user_params) do
      %{valid?: true} = changeset ->
        Accounts.deliver_user_update_email_instructions(
          Ecto.Changeset.apply_action!(changeset, :insert),
          user.email,
          &url(~p"/users/settings/confirm-email/#{&1}")
        )

        conn
        |> put_flash(
          :info,
          gettext("A link to confirm your email change has been sent to the new address.")
        )
        |> redirect(to: ~p"/users/settings")

      changeset ->
        render(conn, :edit, email_form: to_form(%{changeset | action: :insert}))
    end
  end

  def update(conn, %{"action" => "update_password"} = params) do
    %{"user" => user_params} = params
    user = conn.assigns.current_scope.user

    case Accounts.update_user_password(user, user_params) do
      {:ok, {user, _}} ->
        conn
        |> put_flash(:info, gettext("Password updated successfully."))
        |> put_session(:user_return_to, ~p"/users/settings")
        |> UserAuth.log_in_user(user)

      {:error, changeset} ->
        render(conn, :edit, password_form: to_form(changeset))
    end
  end

  @doc ~S"""
  Changes the email with the link sent to the new address.

  ## Examples

      GET /users/settings/confirm-email/c2lnbmVkLXRva2Vu

  """
  def confirm_email(conn, %{"token" => token}) do
    case Accounts.update_user_email(conn.assigns.current_scope.user, token) do
      {:ok, _user} ->
        conn
        |> put_flash(:info, gettext("Email changed successfully."))
        |> redirect(to: ~p"/users/settings")

      {:error, _} ->
        conn
        |> put_flash(:error, gettext("Email change link is invalid or it has expired."))
        |> redirect(to: ~p"/users/settings")
    end
  end

  defp assign_email_and_password_changesets(conn, _opts) do
    user = conn.assigns.current_scope.user

    conn
    |> assign(:email_form, to_form(Accounts.change_user_email(user)))
    |> assign(:password_form, to_form(Accounts.change_user_password(user)))
  end
end
