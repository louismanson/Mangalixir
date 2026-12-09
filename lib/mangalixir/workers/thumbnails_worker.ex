defmodule Mangalixir.Workers.ThumbnailsWorker do
  @moduledoc """
  Exq job that runs `Mangalixir.Mangas.make_thumbnails/0`, one at a time.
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
  Makes the missing thumbnails.

  ## Examples

      iex> perform()
      :ok

  """
  def perform, do: Mangas.make_thumbnails()
end
