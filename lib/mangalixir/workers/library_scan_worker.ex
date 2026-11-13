defmodule Mangalixir.Workers.LibraryScanWorker do
  @moduledoc """
  Exq job that scans the library, see `Mangalixir.LibraryScan.run_scan/1`.
  """

  alias Mangalixir.LibraryScan

  def queue, do: "library"

  def perform(scan_id), do: LibraryScan.run_scan(scan_id)
end
