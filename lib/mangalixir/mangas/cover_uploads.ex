defmodule Mangalixir.Mangas.CoverUploads do
  @moduledoc """
  Stores the cover of an original series in its folder of the library, as
  `series/<Series>/cover.jpg`, so it sits beside its chapters.
  """

  alias Mangalixir.Library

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
  Copies the upload into the series folder `folder`, relative to the library
  root, as its `cover`, and returns its public path. The version in the query
  makes browsers fetch a cover that replaced another.

  ## Examples

      iex> store!(%Plug.Upload{path: "/tmp/plug-1", filename: "cover.png"}, "series/Naruto")
      "/uploads/series/Naruto/cover.png?v=1765123456"

  """
  # sobelow_skip ["Traversal"]
  def store!(%Plug.Upload{path: path, filename: filename}, folder),
    do: filename |> extension() |> store_cover(folder, &File.cp!(path, &1))

  @doc """
  Saves downloaded image bytes as the cover of the series folder `folder`, as
  `store!/2`. `url` gives the extension, `.jpg` when it has none of the image
  ones.

  ## Examples

      iex> store_binary!(image, "https://example.com/covers/12?size=large", "series/Naruto")
      "/uploads/series/Naruto/cover.jpg?v=1765123456"

  """
  # sobelow_skip ["Traversal"]
  def store_binary!(image, url, folder) when is_binary(image),
    do: url |> image_extension() |> store_cover(folder, &File.write!(&1, image))

  @doc """
  Moves the image file at the absolute `path` into the series folder `folder`
  as its cover, as `store!/2`.

  ## Examples

      iex> move!("/library/series/0b0a7c1e.png", "series/Naruto")
      "/uploads/series/Naruto/cover.png?v=1765123456"

  """
  # sobelow_skip ["Traversal"]
  def move!(path, folder),
    do: path |> extension() |> store_cover(folder, &File.rename!(path, &1))

  # sobelow_skip ["Traversal"]
  defp store_cover(extension, folder, write) do
    name = "cover" <> extension
    {:ok, dir} = Library.absolute_path(folder)

    File.mkdir_p!(dir)
    write.(Path.join(dir, name))
    remove_other_covers(dir, name)

    folder
    |> Library.page_urls([name])
    |> hd()
    |> Kernel.<>("?v=#{System.os_time(:second)}")
  end

  # sobelow_skip ["Traversal"]
  defp remove_other_covers(dir, name) do
    dir
    |> File.ls!()
    |> Enum.filter(&(&1 != name and cover_image?(&1)))
    |> Enum.each(&File.rm(Path.join(dir, &1)))
  end

  defp cover_image?(file),
    do:
      file |> Path.rootname() |> String.downcase() == "cover" and
        extension(file) in @image_extensions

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
end
