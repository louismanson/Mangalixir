defmodule Mangalixir.Workers.ThumbnailsWorker do
  @moduledoc """
  Exq job that makes the thumbnails of the library that aren't kept yet, see
  `Mangalixir.Mangas.make_thumbnails/0`. Its queue runs one job at a time, so
  making them leaves the server room for the readers.
  """

  alias Mangalixir.Mangas

  @doc """
  The Exq queue of the job.

  ## Examples

      iex> queue()
      "thumbnails"

  """
  def queue, do: "thumbnails"

  @doc """
  Makes the thumbnails of the library that aren't kept yet.

  ## Examples

      iex> perform()
      :ok

  """
  def perform, do: Mangas.make_thumbnails()
end
