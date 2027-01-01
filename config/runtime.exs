import Config

if System.get_env("PHX_SERVER") do
  config :mangalixir, MangalixirWeb.Endpoint, server: true
end

config :mangalixir, MangalixirWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4000"))]

edition = System.get_env("MANGALIXIR_EDITION", "normal")

case edition do
  "normal" ->
    :ok

  "lite" ->
    config :mangalixir,
      repo: %{adapter: Mangalixir.LiteRepo, dialect: Mangalixir.Dialect.Lite},
      jobs: %{adapter: Mangalixir.Jobs.Oban},
      ecto_repos: [Mangalixir.LiteRepo]

  unknown ->
    raise "MANGALIXIR_EDITION is #{inspect(unknown)}, but it must be normal or lite"
end

case {edition, config_env()} do
  {"lite", :dev} ->
    config :mangalixir, library_path: Path.expand("../priv/lite_uploads", __DIR__)

  {"lite", :prod} ->
    config :mangalixir, Mangalixir.LiteRepo,
      database:
        System.get_env("DATABASE_PATH") ||
          Path.join(System.get_env("DATA_DIR", "/app/data"), "mangalixir.db")

  {"normal", :prod} ->
    database_url =
      System.get_env("DATABASE_URL") ||
        raise """
        environment variable DATABASE_URL is missing.
        For example: ecto://USER:PASS@HOST/DATABASE
        """

    socket_options =
      case System.get_env("ECTO_IPV6") do
        enabled when enabled in ~w(true 1) -> [:inet6]
        _disabled -> []
      end

    config :mangalixir, Mangalixir.PostgresRepo,
      url: database_url,
      pool_size: String.to_integer(System.get_env("POOL_SIZE", "10")),
      socket_options: socket_options

  _other ->
    :ok
end

config :mangalixir, :library_path_override, System.get_env("LIBRARY_PATH")

if redis_url = System.get_env("REDIS_URL") do
  config :exq, url: redis_url
end

if config_env() == :prod do
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  {host, default_scheme, check_origin} =
    case System.get_env("PHX_HOST") do
      nil -> {"localhost", "http", :conn}
      phx_host -> {phx_host, "https", true}
    end

  scheme = System.get_env("PHX_SCHEME", default_scheme)

  default_url_port =
    case scheme do
      "https" -> "443"
      _http -> System.get_env("PORT", "4000")
    end

  url_port = String.to_integer(System.get_env("PHX_URL_PORT", default_url_port))

  config :mangalixir, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :mangalixir, Mangalixir.Mailer, adapter: Swoosh.Adapters.Logger, log_full_email: true

  config :mangalixir, MangalixirWeb.Endpoint,
    url: [host: host, port: url_port, scheme: scheme],
    check_origin: check_origin,
    http: [
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base
end
