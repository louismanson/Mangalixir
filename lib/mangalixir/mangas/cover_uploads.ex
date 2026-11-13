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
  def store!(%Plug.Upload{path: path, filename: filename}),
    do: filename |> extension() |> store_cover(&File.cp!(path, &1))

  @doc """
  Saves downloaded image bytes in the series cover directory and returns
  their public path. `url` gives the extension, `.jpg` when it has none of
  the image ones.
  """
  # sobelow_skip ["Traversal"]
  def store_binary!(image, url) when is_binary(image),
    do: url |> image_extension() |> store_cover(&File.write!(&1, image))

  # Writes the cover with `write`, given its path, under a fresh name.
  # sobelow_skip ["Traversal"]
  defp store_cover(extension, write) do
    stored_name = "#{Ecto.UUID.generate()}#{extension}"

    upload_dir()
    |> tap(&File.mkdir_p!/1)
    |> Path.join(stored_name)
    |> write.()

    "/uploads/series/#{stored_name}"
  end

  defp image_extension(url) do
    url
    |> URI.parse()
    |> Map.get(:path)
    |> to_string()
    |> extension()
    |> known_extension()
  end

  defp known_extension(extension) when extension in @image_extensions, do: extension
  defp known_extension(_extension), do: ".jpg"

  defp extension(filename) do
    filename
    |> Path.extname()
    |> String.downcase()
  end

  defp upload_dir, do: Mangalixir.Library.path("series")
end
