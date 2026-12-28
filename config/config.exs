import Config

config :mangalixir, :scopes,
  user: [
    default: true,
    module: Mangalixir.Accounts.Scope,
    assign_key: :current_scope,
    access_path: [:user, :id],
    schema_key: :user_id,
    schema_type: :id,
    schema_table: :users,
    test_data_fixture: Mangalixir.AccountsFixtures,
    test_setup_helper: :register_and_log_in_user
  ]

config :mangalixir,
  namespace: Mangalixir,
  ecto_repos: [
    case System.get_env("MANGALIXIR_EDITION") do
      "lite" -> Mangalixir.LiteRepo
      _normal -> Mangalixir.PostgresRepo
    end
  ],
  generators: [timestamp_type: :utc_datetime],
  upload_max_bytes: 2_000_000_000,
  library_path: "/library"

config :mangalixir, Mangalixir.PostgresRepo,
  priv: "priv/repo",
  telemetry_prefix: [:mangalixir, :repo]

config :mangalixir, Mangalixir.LiteRepo,
  priv: "priv/lite_repo",
  telemetry_prefix: [:mangalixir, :repo],
  pool_size: 3,
  cache_size: -8000,
  busy_timeout: 15_000,
  default_transaction_mode: :immediate

config :mangalixir, Oban,
  engine: Oban.Engines.Lite,
  repo: Mangalixir.LiteRepo,
  queues: [library: 1, metadata: 1, thumbnails: 1],
  plugins: [Oban.Plugins.Pruner]

config :gettext, :default_locale, "en"

config :exq,
  name: Exq,
  url: "redis://127.0.0.1:6379",
  namespace: "mangalixir",
  queues: [{"library", 2}, {"metadata", 1}, {"thumbnails", 1}],
  max_retries: 3,
  start_on_application: false

config :mangalixir, start_background_jobs: true

config :mangalixir, metadata_request_interval_ms: 1500

config :mangalixir, MangalixirWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: MangalixirWeb.ErrorHTML, json: MangalixirWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Mangalixir.PubSub,
  live_view: [signing_salt: "iVzvrwj4"]

config :mangalixir, Mangalixir.Mailer, adapter: Swoosh.Adapters.Local

config :esbuild,
  version: "0.25.4",
  mangalixir: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

config :tailwind,
  version: "4.1.12",
  mangalixir: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

import_config "#{config_env()}.exs"
