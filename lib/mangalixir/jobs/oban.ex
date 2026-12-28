defmodule Mangalixir.Jobs.Oban do
  @moduledoc """
  The jobs of `Mangalixir.Jobs` on Oban, which keeps them in the database. This
  one Oban worker runs every worker of the app.
  """

  use Oban.Worker, max_attempts: 4

  @behaviour Mangalixir.Jobs

  import Ecto.Query

  require Logger

  alias Mangalixir.Repo
  alias Mangalixir.Workers

  @workers Map.new(
             [
               Workers.FetchMetadataWorker,
               Workers.ImportFolderWorker,
               Workers.LibraryScanWorker,
               Workers.ThumbnailsWorker
             ],
             &{inspect(&1), &1}
           )

  @impl Mangalixir.Jobs
  def child_spec(_opts), do: %{id: Oban, type: :supervisor, start: {__MODULE__, :start_link, []}}

  @doc """
  Starts Oban, after putting back in the queue the jobs a restart cut short.
  The ones without attempts left are discarded.

  ## Examples

      iex> start_link()
      {:ok, #PID<0.321.0>}

  """
  def start_link do
    interrupted = where(Oban.Job, [job], job.state == "executing")

    interrupted
    |> where([job], job.attempt >= job.max_attempts)
    |> Repo.update_all(set: [state: "discarded", discarded_at: DateTime.utc_now()])

    Repo.update_all(interrupted, set: [state: "available"])

    :mangalixir
    |> Application.fetch_env!(Oban)
    |> Oban.start_link()
  end

  @impl Mangalixir.Jobs
  def dashboard?, do: false

  @impl Mangalixir.Jobs
  def enqueue(worker, args, opts) do
    %{worker: inspect(worker), args: args}
    |> new([queue: worker.queue()] ++ unique(opts))
    |> Oban.insert()
    |> enqueued()
  end

  defp unique(unique: true),
    do: [unique: [period: :infinity, states: [:available, :scheduled, :retryable]]]

  defp unique([]), do: []

  defp enqueued({:ok, job}), do: {:ok, job.id}
  defp enqueued({:error, reason}), do: {:error, reason}

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"worker" => worker, "args" => args}}) do
    @workers
    |> Map.fetch!(worker)
    |> apply(:perform, args)

    :ok
  rescue
    exception ->
      Logger.error("#{worker} crashed:\n" <> Exception.format(:error, exception, __STACKTRACE__))
      reraise exception, __STACKTRACE__
  end
end
