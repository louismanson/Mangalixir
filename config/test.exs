import Config

config :bcrypt_elixir, :log_rounds, 1

config :mangalixir, Mangalixir.PostgresRepo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "mangalixir_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

config :mangalixir, Mangalixir.LiteRepo,
  database:
    Path.expand("../mangalixir_lite_test#{System.get_env("MIX_TEST_PARTITION")}.db", __DIR__),
  pool: Ecto.Adapters.SQL.Sandbox

config :mangalixir, Oban, testing: :inline

config :mangalixir, MangalixirWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "9AtqFPS3OVG756UKSlCiHTZnYrPMRkOPoImKKwz0iShsmQ7Stg9K0UJJqqTsSCMq",
  server: false

config :mangalixir, library_path: Path.join(System.tmp_dir!(), "mangalixir-test-library")

config :exq, queue_adapter: Exq.Adapters.Queue.Mock
config :mangalixir, start_background_jobs: false

config :mangalixir,
  metadata_request_interval_ms: 0,
  metadata_req_options: [plug: {Req.Test, Mangalixir.MetadataProviders.HTTP}, retry: false]

config :mangalixir, Mangalixir.Mailer, adapter: Swoosh.Adapters.Test

config :swoosh, :api_client, false

config :logger, level: :warning

config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  enable_expensive_runtime_checks: true

config :phoenix,
  sort_verified_routes_query_params: true
