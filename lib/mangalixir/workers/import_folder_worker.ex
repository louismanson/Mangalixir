defmodule Mangalixir.Workers.ImportFolderWorker do
  @moduledoc """
  Exq job that imports one new library folder as a manga, see
  `Mangalixir.LibraryScan.run_import/2`.
  """

  alias Mangalixir.LibraryScan

  @doc """
  The Exq queue of the job.

  ## Examples

      iex> queue()
      "library"

  """
  def queue, do: "library"

  @doc """
  Imports the library folder at `path` for the scan `scan_id`.

  ## Examples

      iex> perform(3, "Naruto/Chapter 5")
      :ok

  """
  def perform(scan_id, path), do: LibraryScan.run_import(scan_id, path)
end
