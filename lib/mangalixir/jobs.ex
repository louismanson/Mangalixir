defmodule Mangalixir.Jobs do
  @moduledoc """
  Enqueues background jobs on Exq. Each worker names its queue with a
  `queue/0` function, and its job arguments must survive a trip through JSON.
  """

  @doc """
  Enqueues `worker` with `args`. Takes the Exq enqueue options, such as
  `unique_for: seconds`.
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
