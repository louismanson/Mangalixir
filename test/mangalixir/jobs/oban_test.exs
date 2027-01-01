defmodule Mangalixir.Jobs.ObanTest do
  use Mangalixir.DataCase, async: false

  import ExUnit.CaptureLog

  alias Mangalixir.Jobs
  alias Mangalixir.Workers.ImportFolderWorker
  alias Mangalixir.Workers.ThumbnailsWorker

  @moduletag :lite

  defp jobs(state), do: Repo.all_by(Oban.Job, state: state)

  test "only one unique job waits" do
    Oban.Testing.with_testing_mode(:manual, fn ->
      assert {:ok, id} = Jobs.enqueue(ThumbnailsWorker, [], unique: true)
      assert {:ok, ^id} = Jobs.enqueue(ThumbnailsWorker, [], unique: true)

      Repo.update_all(Oban.Job, set: [state: "executing"])
      assert {:ok, next_id} = Jobs.enqueue(ThumbnailsWorker, [], unique: true)
      assert next_id != id
    end)
  end

  test "keeps the queue and the arguments of the worker" do
    Oban.Testing.with_testing_mode(:manual, fn ->
      {:ok, _id} = Jobs.enqueue(ImportFolderWorker, ["Naruto", 5])
    end)

    assert [%{queue: queue, max_attempts: 4, args: %{"args" => ["Naruto", 5]}}] =
             jobs("available")

    assert queue == ImportFolderWorker.queue()
  end

  test "runs only the workers of the app" do
    job = %Oban.Job{args: %{"worker" => "System", "args" => []}}

    assert capture_log(fn ->
             assert_raise KeyError, fn -> Jobs.Oban.perform(job) end
           end) =~ "System crashed"
  end

  test "a restart takes up the jobs it cut short" do
    Oban.Testing.with_testing_mode(:manual, fn ->
      {:ok, id} = Jobs.enqueue(ThumbnailsWorker, [])
      {:ok, last_id} = Jobs.enqueue(ThumbnailsWorker, [])
      Repo.update_all(where(Oban.Job, id: ^id), set: [state: "executing", attempt: 1])
      Repo.update_all(where(Oban.Job, id: ^last_id), set: [state: "executing", attempt: 4])

      assert {:error, {:already_started, _pid}} = Jobs.Oban.start_link()
      assert [%{id: ^id}] = jobs("available")
      assert [%{id: ^last_id}] = jobs("discarded")
    end)
  end
end
