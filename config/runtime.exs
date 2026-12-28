import Config

if System.get_env("PHX_SERVER") do
  config :mangalixir, MangalixirWeb.Endpoint, server: true
end

config :mangalixir, MangalixirWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4000"))]

edition = System.get_env("MANGALIXIR_EDITION", "normal")

case {edition, config_env()} do
  {"normal", _env} ->
    :ok

  {"lite", env} ->
    config :mangalixir,
      repo: %{adapter: Mangalixir.LiteRepo, dialect: Mangalixir.Dialect.Lite},
      jobs: %{adapter: Mangalixir.Jobs.Oban},
      ecto_repos: [Mangalixir.LiteRepo]

    if env == :dev do
      config :mangalixir, library_path: Path.expand("../priv/lite_uploads", __DIR__)
    end

  {unknown, _env} ->
    raise "MANGALIXIR_EDITION is #{inspect(unknown)}, but it must be normal or lite"
end

config :mangalixir, :library_path_override, System.get_env("LIBRARY_PATH")

if redis_url = System.get_env("REDIS_URL") do
  config :exq, url: redis_url
end

if config_env() == :prod do
  case edition do
    "lite" ->
      config :mangalixir, Mangalixir.LiteRepo,
        database:
          System.get_env("DATABASE_PATH") ||
            Path.join(System.get_env("DATA_DIR", "/app/data"), "mangalixir.db")

    "normal" ->
      database_url =
        System.get_env("DATABASE_URL") ||
          raise """
          environment variable DATABASE_URL is missing.
          For example: ecto://USER:PASS@HOST/DATABASE
          """

      maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

      config :mangalixir, Mangalixir.PostgresRepo,
        url: database_url,
        pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
        socket_options: maybe_ipv6
  end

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
