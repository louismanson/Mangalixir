import Config

# Only in tests, remove the complexity from the password hashing algorithm
config :bcrypt_elixir, :log_rounds, 1

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :mangalixir, Mangalixir.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "mangalixir_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :mangalixir, MangalixirWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "9AtqFPS3OVG756UKSlCiHTZnYrPMRkOPoImKKwz0iShsmQ7Stg9K0UJJqqTsSCMq",
  server: false

config :mangalixir, library_path: Path.join(System.tmp_dir!(), "mangalixir-test-library")

# Tests don't need Redis: Exq.Mock runs the jobs inline, in the test process.
config :exq, queue_adapter: Exq.Adapters.Queue.Mock
config :mangalixir, start_background_jobs: false

# The metadata providers answer from `Req.Test` stubs, without waiting.
config :mangalixir,
  metadata_request_interval_ms: 0,
  metadata_req_options: [plug: {Req.Test, Mangalixir.MetadataProviders.HTTP}, retry: false]

# In test we don't send emails
config :mangalixir, Mangalixir.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true
