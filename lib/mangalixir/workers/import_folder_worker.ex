defmodule Mangalixir.Workers.ImportFolderWorker do
  @moduledoc """
  Exq job that imports one new library folder as a manga, see
  `Mangalixir.LibraryScan.run_import/2`.
  """

  alias Mangalixir.LibraryScan

  def queue, do: "library"

  def perform(scan_id, path), do: LibraryScan.run_import(scan_id, path)
end
