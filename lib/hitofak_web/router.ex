defmodule HitoFakWeb.Router do
  use HitoFakWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {HitoFakWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", HitoFakWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/tags", PageController, :tags
    get "/mangas/:id", PageController, :show_manga
    get "/mangas/:id/pages/:page", PageController, :show_manga_page
    get "/admin", PageController, :admin
    get "/admin/manga-fields", PageController, :manga_fields
    post "/admin/manga-fields", PageController, :create_manga_field
    delete "/admin/manga-fields/:id", PageController, :delete_manga_field
    get "/admin/mangas/new", PageController, :new_manga
    post "/admin/mangas", PageController, :create_manga
    get "/admin/mangas/:id/edit", PageController, :edit_manga
    put "/admin/mangas/:id", PageController, :update_manga
    patch "/admin/mangas/:id", PageController, :update_manga
    delete "/admin/mangas/:id", PageController, :delete_manga
  end

  # Other scopes may use custom stacks.
  # scope "/api", HitoFakWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:hitofak, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: HitoFakWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
