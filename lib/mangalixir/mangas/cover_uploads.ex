defmodule Mangalixir.Mangas.CoverUploads do
  @moduledoc """
  Stores uploaded original series cover images in the library folder.
  """

  @image_extensions ~w(.jpg .jpeg .png .gif .webp .avif)

  @doc """
  True for an upload named like an image.

  ## Examples

      iex> image?(%Plug.Upload{filename: "cover.PNG"})
      true

      iex> image?(%Plug.Upload{filename: "notes.txt"})
      false

  """
  def image?(%Plug.Upload{filename: filename}) when is_binary(filename),
    do: extension(filename) in @image_extensions

  def image?(_upload), do: false

  @doc """
  Copies the upload into the series cover directory and returns its public path.

  ## Examples

      iex> store!(%Plug.Upload{path: "/tmp/plug-1", filename: "cover.png"})
      "/uploads/series/0b0a7c1e-5d2f-4a8e-9c3b-1f2e3d4c5b6a.png"

  """
  # sobelow_skip ["Traversal"]
  def store!(%Plug.Upload{path: path, filename: filename}),
    do: filename |> extension() |> store_cover(&File.cp!(path, &1))

  @doc """
  Saves downloaded image bytes in the series cover directory and returns
  their public path. `url` gives the extension, `.jpg` when it has none of
  the image ones.

  ## Examples

      iex> store_binary!(image, "https://example.com/covers/12?size=large")
      "/uploads/series/0b0a7c1e-5d2f-4a8e-9c3b-1f2e3d4c5b6a.jpg"

  """
  # sobelow_skip ["Traversal"]
  def store_binary!(image, url) when is_binary(image),
    do: url |> image_extension() |> store_cover(&File.write!(&1, image))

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
