defmodule Mangalixir.Mangas.CoverUploads do
  @moduledoc """
  Stores uploaded original series cover images in the library folder.
  """

  @image_extensions ~w(.jpg .jpeg .png .gif .webp .avif)

  def image?(%Plug.Upload{filename: filename}) when is_binary(filename),
    do: extension(filename) in @image_extensions

  def image?(_upload), do: false

  @doc """
  Copies the upload into the series cover directory and returns its public path.
  """
  # sobelow_skip ["Traversal"]
  def store!(%Plug.Upload{path: path, filename: filename}) do
    stored_name = "#{Ecto.UUID.generate()}#{extension(filename)}"

    upload_dir()
    |> tap(&File.mkdir_p!/1)
    |> Path.join(stored_name)
    |> then(&File.cp!(path, &1))

    "/uploads/series/#{stored_name}"
  end

  defp extension(filename) do
    filename
    |> Path.extname()
    |> String.downcase()
  end

  defp upload_dir, do: Mangalixir.Library.path("series")
end
