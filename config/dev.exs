import Config

config :mangalixir, Mangalixir.PostgresRepo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "mangalixir_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

config :mangalixir, Mangalixir.LiteRepo,
  database: Path.expand("../mangalixir_lite_dev.db", __DIR__),
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

config :mangalixir, library_path: Path.expand("../priv/static/uploads", __DIR__)

config :mangalixir, MangalixirWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "M0ltwM3Sy0DN2V1egt4T/Ok3qgJD+38vyzerCQ6VOc7/J/UmAFXoqXyU2qCoF7Ze",
  watchers: [
    esbuild: {Esbuild, :install_and_run, [:mangalixir, ~w(--sourcemap=inline --watch)]},
    tailwind: {Tailwind, :install_and_run, [:mangalixir, ~w(--watch)]}
  ]

config :mangalixir, MangalixirWeb.Endpoint,
  live_reload: [
    web_console_logger: true,
    patterns: [
      ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$",
      ~r"priv/gettext/.*\.po$",
      ~r"lib/mangalixir_web/router\.ex$",
      ~r"lib/mangalixir_web/(controllers|live|components)/.*\.(ex|heex)$"
    ]
  ]

config :mangalixir, dev_routes: true

config :logger, :default_formatter, format: "[$level] $message\n"

config :phoenix, :stacktrace_depth, 20

config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  debug_heex_annotations: true,
  debug_attributes: true,
  enable_expensive_runtime_checks: true

config :swoosh, :api_client, false
