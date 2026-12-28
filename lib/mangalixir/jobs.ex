defmodule Mangalixir.Jobs do
  @moduledoc """
  Enqueues background jobs. Each worker names its queue with a `queue/0`
  function, and its job arguments must survive a trip through JSON.

  The jobs run on the adapter of the settings, or on `Mangalixir.Jobs.Exq`
  without any:

      config :mangalixir, :jobs, %{adapter: Mangalixir.Jobs.Exq}

  """

  @callback child_spec(keyword()) :: Supervisor.child_spec()
  @callback dashboard?() :: boolean()
  @callback enqueue(module(), list(), keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  The process that runs the jobs.

  ## Examples

      iex> child_spec([])
      %{id: Exq, ...}

  """
  def child_spec(opts), do: adapter().child_spec(opts)

  @doc """
  Whether the jobs have a dashboard at `/admin/jobs`.

  ## Examples

      iex> dashboard?()
      true

  """
  def dashboard?, do: adapter().dashboard?()

  @doc """
  Enqueues `worker` with `args`. With `unique: true`, at most one such job
  waits while another runs.

  ## Examples

      iex> enqueue(Mangalixir.Workers.LibraryScanWorker, [scan_id])
      {:ok, "f5f2a1c0-7d2e-4c1b-9a51-0d6a1b9e2c33"}

  """
  def enqueue(worker, args, opts \\ []) when is_atom(worker) and is_list(args),
    do: adapter().enqueue(worker, args, opts)

  defp adapter do
    Application.get_env(:mangalixir, :jobs, %{})
    |> Map.get(:adapter, Mangalixir.Jobs.Exq)
  end
end
