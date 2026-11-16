defmodule MangalixirWeb.Router do
  use MangalixirWeb, :router

  import MangalixirWeb.UserAuth
  import ExqUIWeb.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug MangalixirWeb.Locale
    plug MangalixirWeb.SettingsAssigns
    plug :put_root_layout, html: {MangalixirWeb.Layouts, :root}
    plug :protect_from_forgery

    # The img-src hosts after gravatar serve the metadata providers' thumbnails,
    # shown when the admin identifies a manga or series.
    plug :put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'self'; base-uri 'self'; object-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://www.gravatar.com https://ehgt.org https://*.nhentai.net https://s4.anilist.co https://lain.bgm.tv; font-src 'self' data:; connect-src 'self' ws: wss:"
    }

    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # The adult alert is answered before anything else, so it stays open.
  scope "/", MangalixirWeb do
    pipe_through :browser

    post "/adult-alert", AdultAlertController, :accept
  end

  # The library pages are public unless the app settings ask for an account.
  scope "/", MangalixirWeb do
    pipe_through [:browser, :require_library_access]

    get "/", PageController, :home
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

    # The admin LiveViews. The pipeline checks the page request and the hooks
    # check again when the socket connects.
    live_session :admin,
      on_mount: [{MangalixirWeb.UserAuth, :require_admin}, MangalixirWeb.LiveLayoutAssigns],
      session: {MangalixirWeb.Locale, :live_session, []} do
      live "/library", LibraryScanLive, :index
      live "/mangas/:id/identify", MetadataIdentifyLive, :manga
      live "/original-series/:id/identify", MetadataIdentifyLive, :series
    end

    # The Exq dashboard brings its own live_session and layout, so the admin
    # hook runs again here when the socket connects.
    live_exq_ui("/jobs",
      live_session_name: :admin_jobs,
      live_session_on_mount: {MangalixirWeb.UserAuth, :require_admin}
    )
  end

  # Other scopes may use custom stacks.
  # scope "/api", MangalixirWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:mangalixir, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: MangalixirWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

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
end
