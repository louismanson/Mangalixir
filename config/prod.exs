import Config

config :mangalixir, MangalixirWeb.Endpoint,
  cache_static_manifest: "priv/static/cache_manifest.json"

case System.get_env("FORCE_SSL") do
  force_ssl when force_ssl in ~w(true 1) ->
    config :mangalixir, MangalixirWeb.Endpoint,
      force_ssl: [
        rewrite_on: [:x_forwarded_proto],
        exclude: [
          hosts: ["localhost", "127.0.0.1"]
        ]
      ]

  _plain_http ->
    :ok
end

config :swoosh, api_client: Swoosh.ApiClient.Req

config :swoosh, local: false

config :logger, level: :info
