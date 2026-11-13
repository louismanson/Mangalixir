defmodule Mangalixir.Workers.FetchMetadataWorker do
  @moduledoc """
  Exq job that looks up the metadata of a manga or an original series on the
  external providers, see `Mangalixir.MetadataProviders.run_fetch/2`. Its
  queue runs one job at a time, so the sites see few requests.
  """

  alias Mangalixir.MetadataProviders

  def queue, do: "metadata"

  def perform("manga", id), do: MetadataProviders.run_fetch(:manga, id)
  def perform("series", id), do: MetadataProviders.run_fetch(:series, id)
end
