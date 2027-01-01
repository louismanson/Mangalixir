defmodule Mangalixir.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    Vix.Vips.cache_set_max(0)

    children = [
      {DNSCluster, query: Application.get_env(:mangalixir, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Mangalixir.PubSub}
    ]

    opts = [strategy: :one_for_one, name: Mangalixir.Supervisor]

    :mangalixir
    |> Application.get_env(:start_background_jobs, true)
    |> background_jobs()
    |> then(&([MangalixirWeb.Telemetry | repos()] ++ children ++ &1 ++ [MangalixirWeb.Endpoint]))
    |> Supervisor.start_link(opts)
  end

  defp repos, do: Application.fetch_env!(:mangalixir, :ecto_repos)

  defp background_jobs(true = _start?), do: [Mangalixir.Jobs, Mangalixir.LibraryScan.Scheduler]
  defp background_jobs(false = _start?), do: []

  @impl true
  def config_change(changed, _new, removed) do
    MangalixirWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
