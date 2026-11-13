# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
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
  ecto_repos: [Mangalixir.Repo],
  generators: [timestamp_type: :utc_datetime],
  upload_max_bytes: 2_000_000_000,
  # The library folder until the admin saves another upload path.
  library_path: "/library"

config :gettext, :default_locale, "en"

# Background jobs run on Exq (Redis), started after the Repo by `Mangalixir.Application`.
# A URL, because Exq would hand Redix a nil password otherwise, which it refuses.
config :exq,
  name: Exq,
  url: "redis://127.0.0.1:6379",
  namespace: "mangalixir",
  # The metadata queue runs one job at a time, so the providers see few requests.
  queues: [{"library", 2}, {"metadata", 1}],
  max_retries: 3,
  start_on_application: false

config :mangalixir, start_background_jobs: true

# The wait before each request to a metadata provider.
config :mangalixir, metadata_request_interval_ms: 1500

# Configure the endpoint
config :mangalixir, MangalixirWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: MangalixirWeb.ErrorHTML, json: MangalixirWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Mangalixir.PubSub,
  live_view: [signing_salt: "iVzvrwj4"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :mangalixir, Mangalixir.Mailer, adapter: Swoosh.Adapters.Local

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  mangalixir: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  mangalixir: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
