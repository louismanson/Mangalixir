defmodule Mangalixir.Jobs do
  @moduledoc """
  Enqueues background jobs on Exq. Each worker names its queue with a
  `queue/0` function, and its job arguments must survive a trip through JSON.
  """

  @doc """
  Enqueues `worker` with `args`. Takes the Exq enqueue options, such as
  `unique_for: seconds`.

  ## Examples

      iex> enqueue(Mangalixir.Workers.LibraryScanWorker, [scan_id])
      {:ok, "f5f2a1c0-7d2e-4c1b-9a51-0d6a1b9e2c33"}

  """
  def enqueue(worker, args, opts \\ []) when is_atom(worker) and is_list(args) do
    case Exq.enqueue(Exq, worker.queue(), worker, args, opts) do
      {:ok, jid} -> {:ok, jid}
      {:conflict, jid} -> {:ok, jid}
      {:deferred, jid} -> {:ok, jid}
      {:error, reason} -> {:error, reason}
    end
  end
end
