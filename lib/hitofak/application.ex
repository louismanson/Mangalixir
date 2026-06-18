defmodule HitoFak.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      HitoFakWeb.Telemetry,
      HitoFak.Repo,
      {DNSCluster, query: Application.get_env(:hitofak, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: HitoFak.PubSub},
      # Start a worker by calling: HitoFak.Worker.start_link(arg)
      # {HitoFak.Worker, arg},
      # Start to serve requests, typically the last entry
      HitoFakWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: HitoFak.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    HitoFakWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
