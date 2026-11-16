defmodule MangalixirWeb.UserSessionController do
  @moduledoc """
  Logging in, with a magic link or a password, and out.
  """

  use MangalixirWeb, :controller

  alias Mangalixir.Accounts
  alias MangalixirWeb.UserAuth

  @doc ~S"""
  The log in page.

  ## Examples

      GET /users/log-in

  """
  def new(conn, _params) do
    email = get_in(conn.assigns, [:current_scope, Access.key(:user), Access.key(:email)])
    form = Phoenix.Component.to_form(%{"email" => email}, as: "user")

    render(conn, :new, form: form)
  end

  @doc ~S"""
  Logs in with a magic link token, or with email and password. With an
  email alone, it sends a magic link, and says the same whether the email is
  registered or not, so the form doesn't reveal accounts.

  ## Examples

      POST /users/log-in

  """
  def create(conn, %{"user" => %{"token" => token} = user_params} = params) do
    info =
      case params do
        %{"_action" => "confirmed"} -> gettext("User confirmed successfully.")
        _ -> gettext("Welcome back!")
      end

    case Accounts.login_user_by_magic_link(token) do
      {:ok, {user, _expired_tokens}} ->
        conn
        |> put_flash(:info, info)
        |> UserAuth.log_in_user(user, user_params)

      {:error, :not_found} ->
        conn
        |> put_flash(:error, gettext("The link is invalid or it has expired."))
        |> render(:new, form: Phoenix.Component.to_form(%{}, as: "user"))
    end
  end

  def create(conn, %{"user" => %{"email" => email, "password" => password} = user_params}) do
    if user = Accounts.get_user_by_email_and_password(email, password) do
      conn
      |> put_flash(:info, gettext("Welcome back!"))
      |> UserAuth.log_in_user(user, user_params)
    else
      form = Phoenix.Component.to_form(user_params, as: "user")

      conn
      |> put_flash(:error, gettext("Invalid email or password"))
      |> render(:new, form: form)
    end
  end

  def create(conn, %{"user" => %{"email" => email}}) do
    if user = Accounts.get_user_by_email(email) do
      Accounts.deliver_login_instructions(
        user,
        &url(~p"/users/log-in/#{&1}")
      )
    end

    info =
      gettext(
        "If your email is in our system, you will receive instructions for logging in shortly."
      )

    conn
    |> put_flash(:info, info)
    |> redirect(to: ~p"/users/log-in")
  end

  @doc ~S"""
  The page that confirms a magic link before logging in with it.

  ## Examples

      GET /users/log-in/c2lnbmVkLXRva2Vu

  """
  def confirm(conn, %{"token" => token}) do
    if user = Accounts.get_user_by_magic_link_token(token) do
      form = Phoenix.Component.to_form(%{"token" => token}, as: "user")

      conn
      |> assign(:user, user)
      |> assign(:form, form)
      |> render(:confirm)
    else
      conn
      |> put_flash(:error, gettext("Magic link is invalid or it has expired."))
      |> redirect(to: ~p"/users/log-in")
    end
  end

  @doc ~S"""
  Logs out.

  ## Examples

      DELETE /users/log-out

  """
  def delete(conn, _params) do
    conn
    |> put_flash(:info, gettext("Logged out successfully."))
    |> UserAuth.log_out_user()
  end
end
