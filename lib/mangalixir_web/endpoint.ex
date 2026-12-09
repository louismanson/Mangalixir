defmodule MangalixirWeb.Endpoint do
  @moduledoc """
  The HTTP endpoint of the app.

  `/uploads` serves the library folder, wherever it is: the pages of the CBZ
  and PDF mangas come out of their archives, see `MangalixirWeb.ArchivePages`,
  and every other file from disk. `/thumbs` serves their thumbnails, see
  `MangalixirWeb.Thumbnails`. The session cookie is signed, not
  encrypted.
  """

  use Phoenix.Endpoint, otp_app: :mangalixir

  @session_options [
    store: :cookie,
    key: "_mangalixir_key",
    signing_salt: "5aUB1Em5",
    same_site: "Lax"
  ]

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options]],
    longpoll: [connect_info: [session: @session_options]]

  plug MangalixirWeb.ArchivePages, at: "/uploads"
  plug MangalixirWeb.Thumbnails, at: "/thumbs"

  plug Plug.Static,
    at: "/uploads",
    from: {Mangalixir.Library, :root, []},
    gzip: false,
    cache_control_for_etags: "public, max-age=86400"

  plug Plug.Static,
    at: "/",
    from: :mangalixir,
    gzip: not code_reloading?,
    only: MangalixirWeb.static_paths(),
    raise_on_missing_only: false

  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :mangalixir
  end

  plug Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    length: Application.compile_env(:mangalixir, :upload_max_bytes),
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug MangalixirWeb.Router
end
