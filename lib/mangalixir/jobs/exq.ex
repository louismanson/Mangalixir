defmodule Mangalixir.Jobs.Exq do
  @moduledoc """
  The jobs of `Mangalixir.Jobs` on Exq, which keeps them in Redis.
  """

  @behaviour Mangalixir.Jobs

  @unique_for_seconds 86_400

  @impl true
  def child_spec(opts), do: Exq.child_spec(opts)

  @impl true
  def dashboard?, do: true

  @impl true
  def enqueue(worker, args, opts) do
    case Exq.enqueue(Exq, worker.queue(), worker, args, exq_opts(opts)) do
      {:ok, jid} -> {:ok, jid}
      {:conflict, jid} -> {:ok, jid}
      {:deferred, jid} -> {:ok, jid}
      {:error, reason} -> {:error, reason}
    end
  end

  defp exq_opts(unique: true), do: [unique_for: @unique_for_seconds, unique_until: :serial]
  defp exq_opts([]), do: []
end
