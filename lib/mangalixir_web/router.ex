defmodule MangalixirWeb.Router do
  @moduledoc """
  The routes of the app. The library pages are public unless the settings ask for
  an account. The admin LiveViews and the Exq dashboard check the admin again
  when their socket connects. The Content Security Policy lets in the thumbnails
  of the metadata providers.
  """

  use MangalixirWeb, :router

  import MangalixirWeb.UserAuth
  import ExqUIWeb.Router

  alias Mangalixir.Jobs

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug MangalixirWeb.Locale
    plug MangalixirWeb.SettingsAssigns
    plug :put_root_layout, html: {MangalixirWeb.Layouts, :root}
    plug :protect_from_forgery

    plug :put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'self'; base-uri 'self'; object-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://www.gravatar.com https://ehgt.org https://*.nhentai.net https://s4.anilist.co https://lain.bgm.tv; font-src 'self' data:; connect-src 'self' ws: wss:"
    }

    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", MangalixirWeb do
    pipe_through :browser

    post "/adult-alert", AdultAlertController, :accept
  end

  scope "/", MangalixirWeb do
    pipe_through [:browser, :require_library_access]

    get "/", PageController, :home
    get "/search-suggestions", PageController, :search_suggestions
    get "/ebooks", PageController, :ebooks
    get "/artists", PageController, :artists
    get "/artists/:artist_name", PageController, :artist
    get "/circles", PageController, :circles
    get "/circles/:circle_name", PageController, :circle
    get "/types", PageController, :types
    get "/types/:type_name", PageController, :type
    get "/languages", PageController, :languages
    get "/languages/:language_name", PageController, :language
    get "/characters", PageController, :characters
    get "/characters/:character_name", PageController, :character
    get "/series", PageController, :series
    get "/series/:series_name", PageController, :series_mangas
    get "/original-series", PageController, :original_series
    get "/original-series/:original_series_name", PageController, :original_series_show
    get "/tags", PageController, :tags
    get "/tags/:tag_name", PageController, :tag
    get "/mangas/:id", PageController, :show_manga
    get "/mangas/:id/pages/:page", PageController, :show_manga_page
  end

  scope "/admin", MangalixirWeb do
    pipe_through [:browser, :require_authenticated_user, :require_admin_user]

    get "/", PageController, :admin
    get "/manga-fields", PageController, :manga_fields
    post "/manga-fields", PageController, :create_manga_field
    delete "/manga-fields/:id", PageController, :delete_manga_field
    get "/original-series", PageController, :admin_original_series
    get "/original-series/new", PageController, :new_original_series
    post "/original-series", PageController, :create_original_series
    get "/original-series/:id/edit", PageController, :edit_original_series
    put "/original-series/:id", PageController, :update_original_series
    delete "/original-series/:id", PageController, :delete_original_series
    get "/mangas/new", PageController, :new_manga
    post "/mangas", PageController, :create_manga
    get "/mangas/import", PageController, :import_mangas_new
    post "/mangas/import", PageController, :import_mangas
    get "/mangas/:id/edit", PageController, :edit_manga
    put "/mangas/:id", PageController, :update_manga
    patch "/mangas/:id", PageController, :update_manga
    delete "/mangas/:id", PageController, :delete_manga
    get "/settings", AppSettingsController, :edit
    put "/settings", AppSettingsController, :update

    live_session :admin,
      on_mount: [{MangalixirWeb.UserAuth, :require_admin}, MangalixirWeb.LiveLayoutAssigns],
      session: {MangalixirWeb.Locale, :live_session, []} do
      live "/library", LibraryScanLive, :index
      live "/mangas/:id/identify", MetadataIdentifyLive, :manga
      live "/original-series/:id/identify", MetadataIdentifyLive, :series
    end

    scope "/" do
      pipe_through :require_jobs_dashboard

      live_exq_ui("/jobs",
        live_session_name: :admin_jobs,
        live_session_on_mount: {MangalixirWeb.UserAuth, :require_admin}
      )
    end
  end

  if Application.compile_env(:mangalixir, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: MangalixirWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  scope "/", MangalixirWeb do
    pipe_through [:browser, :redirect_if_user_is_authenticated]

    get "/users/register", UserRegistrationController, :new
    post "/users/register", UserRegistrationController, :create
  end

  scope "/", MangalixirWeb do
    pipe_through [:browser, :require_authenticated_user]

    get "/users/settings", UserSettingsController, :edit
    put "/users/settings", UserSettingsController, :update
    get "/users/settings/confirm-email/:token", UserSettingsController, :confirm_email
  end

  scope "/", MangalixirWeb do
    pipe_through [:browser]

    get "/users/log-in", UserSessionController, :new
    get "/users/log-in/:token", UserSessionController, :confirm
    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end

  defp require_jobs_dashboard(conn, _opts), do: jobs_dashboard(Jobs.dashboard?(), conn)

  defp jobs_dashboard(true = _dashboard?, conn), do: conn

  defp jobs_dashboard(false = _dashboard?, conn),
    do: raise(Phoenix.Router.NoRouteError, conn: conn, router: __MODULE__)
end
