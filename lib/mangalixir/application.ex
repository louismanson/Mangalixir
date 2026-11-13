defmodule Mangalixir.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      MangalixirWeb.Telemetry,
      Mangalixir.Repo,
      {DNSCluster, query: Application.get_env(:mangalixir, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Mangalixir.PubSub}
    ]

    opts = [strategy: :one_for_one, name: Mangalixir.Supervisor]

    :mangalixir
    |> Application.get_env(:start_background_jobs, true)
    |> background_jobs()
    |> then(&(children ++ &1 ++ [MangalixirWeb.Endpoint]))
    |> Supervisor.start_link(opts)
  end

  # Tests run the jobs inline with Exq.Mock, so they start neither Exq nor the
  # periodic library scan.
  defp background_jobs(true = _start?), do: [Exq, Mangalixir.LibraryScan.Scheduler]
  defp background_jobs(false = _start?), do: []

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    MangalixirWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
