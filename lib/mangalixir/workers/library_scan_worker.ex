defmodule Mangalixir.Workers.LibraryScanWorker do
  @moduledoc """
  Job that scans the library, see `Mangalixir.LibraryScan.run_scan/1`.
  """

  alias Mangalixir.LibraryScan

  @doc """
  The queue of the job.

  ## Examples

      iex> queue()
      "library"

  """
  def queue, do: "library"

  @doc """
  Runs the scan `scan_id`.

  ## Examples

      iex> perform(3)
      :ok

  """
  def perform(scan_id), do: LibraryScan.run_scan(scan_id)
end
