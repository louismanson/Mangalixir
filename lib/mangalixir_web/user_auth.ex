defmodule MangalixirWeb.UserAuth do
  @moduledoc """
  Plugs and LiveView hooks for user authentication.

  Sessions live in the database, see `Mangalixir.Accounts.UserToken`. The
  remember me cookie lasts 14 days, as the session token does, and a token
  older than 7 days is reissued on the next request. Logging in or out
  renews the session, which prevents session fixation.
  """

  use MangalixirWeb, :verified_routes
  use Gettext, backend: MangalixirWeb.Gettext

  import Plug.Conn
  import Phoenix.Controller

  alias Mangalixir.Accounts
  alias Mangalixir.Accounts.Scope

  @max_cookie_age_in_days 14
  @remember_me_cookie "_mangalixir_web_user_remember_me"
  @remember_me_options [
    sign: true,
    max_age: @max_cookie_age_in_days * 24 * 60 * 60,
    same_site: "Lax"
  ]

  @session_reissue_age_in_days 7

  @doc """
  Logs the user in.

  Redirects to the page the user asked for before logging in, or else to
  the admin for an admin and home for anyone else.

  ## Examples

      iex> log_in_user(conn, user, %{"remember_me" => "true"})
      %Plug.Conn{status: 302}

  """
  def log_in_user(conn, user, params \\ %{}) do
    user_return_to = get_session(conn, :user_return_to)

    conn
    |> create_or_extend_session(user, params)
    |> redirect(to: user_return_to || signed_in_path(user))
  end

  @doc """
  Logs the user out.

  Clears the whole session and disconnects the user's LiveViews.

  ## Examples

      iex> log_out_user(conn)
      %Plug.Conn{status: 302}

  """
  def log_out_user(conn) do
    user_token = get_session(conn, :user_token)
    user_token && Accounts.delete_user_session_token(user_token)

    if live_socket_id = get_session(conn, :live_socket_id) do
      MangalixirWeb.Endpoint.broadcast(live_socket_id, "disconnect", %{})
    end

    conn
    |> renew_session(nil)
    |> delete_resp_cookie(@remember_me_cookie, @remember_me_options)
    |> redirect(to: ~p"/")
  end

  @doc """
  Authenticates the user by looking into the session and remember me token.

  Reissues the session token when it is older than 7 days.

  ## Examples

      plug :fetch_current_scope_for_user

  """
  def fetch_current_scope_for_user(conn, _opts) do
    with {token, conn} <- ensure_user_token(conn),
         {user, token_inserted_at} <- Accounts.get_user_by_session_token(token) do
      conn
      |> assign(:current_scope, Scope.for_user(user))
      |> maybe_reissue_user_session_token(user, token_inserted_at)
    else
      nil -> assign(conn, :current_scope, Scope.for_user(nil))
    end
  end

  defp ensure_user_token(conn) do
    if token = get_session(conn, :user_token) do
      {token, conn}
    else
      conn = fetch_cookies(conn, signed: [@remember_me_cookie])

      if token = conn.cookies[@remember_me_cookie] do
        {token, conn |> put_token_in_session(token) |> put_session(:user_remember_me, true)}
      else
        nil
      end
    end
  end

  defp maybe_reissue_user_session_token(conn, user, token_inserted_at) do
    token_age = DateTime.diff(DateTime.utc_now(:second), token_inserted_at, :day)

    if token_age >= @session_reissue_age_in_days do
      create_or_extend_session(conn, user, %{})
    else
      conn
    end
  end

  defp create_or_extend_session(conn, user, params) do
    token = Accounts.generate_user_session_token(user)
    remember_me = get_session(conn, :user_remember_me)

    conn
    |> renew_session(user)
    |> put_token_in_session(token)
    |> maybe_write_remember_me_cookie(token, params, remember_me)
  end

  defp renew_session(conn, user) when conn.assigns.current_scope.user.id == user.id do
    conn
  end

  defp renew_session(conn, _user) do
    delete_csrf_token()

    conn
    |> configure_session(renew: true)
    |> clear_session()
  end

  defp maybe_write_remember_me_cookie(conn, token, %{"remember_me" => "true"}, _),
    do: write_remember_me_cookie(conn, token)

  defp maybe_write_remember_me_cookie(conn, token, _params, true),
    do: write_remember_me_cookie(conn, token)

  defp maybe_write_remember_me_cookie(conn, _token, _params, _), do: conn

  defp write_remember_me_cookie(conn, token) do
    conn
    |> put_session(:user_remember_me, true)
    |> put_resp_cookie(@remember_me_cookie, token, @remember_me_options)
  end

  defp put_token_in_session(conn, token) do
    put_session(conn, :user_token, token)
  end

  @doc """
  Plug for routes that require the user to have logged in within the last
  10 minutes.

  ## Examples

      plug :require_sudo_mode

  """
  def require_sudo_mode(conn, _opts) do
    if Accounts.sudo_mode?(conn.assigns.current_scope.user, -10) do
      conn
    else
      conn
      |> put_flash(:error, gettext("You must re-authenticate to access this page."))
      |> maybe_store_return_to()
      |> redirect(to: ~p"/users/log-in")
      |> halt()
    end
  end

  @doc """
  Plug for routes that require the user to not be authenticated.

  ## Examples

      pipe_through [:browser, :redirect_if_user_is_authenticated]

  """
  def redirect_if_user_is_authenticated(conn, _opts) do
    if conn.assigns.current_scope do
      conn
      |> redirect(to: signed_in_path(conn.assigns.current_scope.user))
      |> halt()
    else
      conn
    end
  end

  defp signed_in_path(%{role: :admin}), do: ~p"/admin"
  defp signed_in_path(_user), do: ~p"/"

  @doc """
  Plug for routes that require the user to be authenticated.

  ## Examples

      pipe_through [:browser, :require_authenticated_user]

  """
  def require_authenticated_user(conn, _opts) do
    if conn.assigns.current_scope && conn.assigns.current_scope.user do
      conn
    else
      conn
      |> put_flash(:error, gettext("You must log in to access this page."))
      |> maybe_store_return_to()
      |> redirect(to: ~p"/users/log-in")
      |> halt()
    end
  end

  @doc """
  Plug for the library pages: open to everyone while the library is public,
  see `MangalixirWeb.SettingsAssigns`, and to logged in users otherwise.

  ## Examples

      pipe_through [:browser, :require_library_access]

  """
  def require_library_access(%{assigns: %{public_library: true}} = conn, _opts), do: conn
  def require_library_access(conn, opts), do: require_authenticated_user(conn, opts)

  @doc """
  Plug for admin-only routes.

  ## Examples

      pipe_through [:browser, :require_authenticated_user, :require_admin_user]

  """
  def require_admin_user(conn, _opts) do
    user = conn.assigns.current_scope && conn.assigns.current_scope.user

    case Bodyguard.permit(Accounts, :access_admin, user) do
      :ok ->
        conn

      {:error, _reason} ->
        conn
        |> put_flash(:error, gettext("You must be an admin to access this page."))
        |> redirect(to: ~p"/")
        |> halt()
    end
  end

  @doc """
  LiveView `on_mount` hooks, the counterpart of the plugs above:

    * `:mount_current_scope` assigns the `current_scope` of the session.
    * `:require_admin` also halts with a redirect unless the user is an admin.

  The plugs already check each page request; these check again when the
  socket connects.

  ## Examples

      live_session :admin, on_mount: [{MangalixirWeb.UserAuth, :require_admin}] do
        live "/library-scan", LibraryScanLive
      end

  """
  def on_mount(:mount_current_scope, _params, session, socket) do
    {:cont, mount_current_scope(socket, session)}
  end

  def on_mount(:require_admin, _params, session, socket) do
    socket = mount_current_scope(socket, session)

    socket.assigns.current_scope
    |> scope_user()
    |> then(&Bodyguard.permit(Accounts, :access_admin, &1))
    |> admin_mount(socket)
  end

  defp admin_mount(:ok, socket), do: {:cont, socket}

  defp admin_mount({:error, _reason}, socket) do
    socket
    |> Phoenix.LiveView.put_flash(:error, gettext("You must be an admin to access this page."))
    |> Phoenix.LiveView.redirect(to: ~p"/")
    |> then(&{:halt, &1})
  end

  defp mount_current_scope(socket, session) do
    Phoenix.Component.assign_new(socket, :current_scope, fn ->
      session
      |> Map.get("user_token")
      |> session_user()
      |> Scope.for_user()
    end)
  end

  defp session_user(nil), do: nil

  defp session_user(token) do
    case Accounts.get_user_by_session_token(token) do
      {user, _token_inserted_at} -> user
      nil -> nil
    end
  end

  defp scope_user(%Scope{user: user}), do: user
  defp scope_user(_scope), do: nil

  defp maybe_store_return_to(%{method: "GET"} = conn) do
    put_session(conn, :user_return_to, current_path(conn))
  end

  defp maybe_store_return_to(conn), do: conn
end
