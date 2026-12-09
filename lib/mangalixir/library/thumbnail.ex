defmodule Mangalixir.Library.Thumbnail do
  @moduledoc """
  WebP thumbnails of the library images for covers and galleries, 480 pixels
  wide and at most 16383 tall, the most WebP allows. Each is made the first
  time it is asked for and kept in `.thumbs/`, see `Mangalixir.Library.Cache`,
  named after its page, URL-encoded so the name has no `/` or `@`.
  """

  alias Mangalixir.Library
  alias Mangalixir.Library.Archive
  alias Mangalixir.Library.Cache
  alias Mangalixir.MangaImports.Metadata
  alias Vix.Vips.Image
  alias Vix.Vips.Operation

  @width 480
  @max_height 16_383
  @quality 75

  @doc """
  The thumbnail of the image at `relative_path`, or of its page `page` when it
  is an archive, with the stamp of its source. `{:error, :not_found}` when
  there is no such image and `{:error, :unprocessable}` when it can't be
  shrunk.

  ## Examples

      iex> fetch("Naruto/Chapter 5.cbz", "001.jpg")
      {:ok, <<82, 73, 70, 70, ...>>, "1048576-1765123456"}

      iex> fetch("Naruto/cover.jpg", nil)
      {:ok, <<82, 73, 70, 70, ...>>, "204800-1765123456"}

      iex> fetch("Naruto/missing.cbz", "001.jpg")
      {:error, :not_found}

  """
  def fetch(relative_path, page) do
    with {:ok, file, make, stamp} <- source(Library.root(), relative_path, page),
         {:ok, webp} <- Cache.fetch(file, make) do
      {:ok, webp, stamp}
    end
  end

  @doc """
  Makes the missing thumbnails of the library images at `urls`, skipping any
  other URL.

  ## Examples

      iex> ensure(["/uploads/Naruto/Chapter%205.cbz/001.jpg", "https://example.com/a.jpg", nil])
      :ok

  """
  def ensure(urls) do
    root = Library.root()

    Enum.each(urls, &ensure_url(root, &1))
  end

  defp ensure_url(root, url) when is_binary(url), do: ensure_path(root, URI.parse(url))
  defp ensure_url(_root, nil), do: :ok

  defp ensure_path(root, %URI{host: nil, path: "/uploads/" <> path}) do
    {relative_path, page} = path |> String.split("/") |> Library.locate()

    with {:ok, file, make, _stamp} <- source(root, relative_path, page) do
      Cache.ensure(file, make)
    end
  end

  defp ensure_path(_root, _other), do: :ok

  defp source(root, relative_path, page) do
    with {:ok, relative_path} <- visible(relative_path),
         path = Path.join(root, relative_path),
         {:ok, stamp} <- Cache.stamp(path) do
      {:ok, cache_file(root, relative_path, page, stamp), fn -> make(path, page) end, stamp}
    end
  end

  defp visible(relative_path) do
    case Path.safe_relative(relative_path) do
      {:ok, "." <> _hidden} -> {:error, :not_found}
      {:ok, ""} -> {:error, :not_found}
      {:ok, relative_path} -> {:ok, relative_path}
      :error -> {:error, :not_found}
    end
  end

  defp make(path, page), do: path |> read_source(page) |> shrink()

  defp read_source(path, nil = _page), do: path |> Metadata.image_file?() |> read_image(path)
  defp read_source(path, page), do: Archive.read_page(path, page)

  # sobelow_skip ["Traversal"]
  defp read_image(true = _image?, path), do: File.read(path)
  defp read_image(false = _image?, _path), do: {:error, :not_found}

  defp shrink({:ok, binary}) do
    with {:ok, image} <-
           Operation.thumbnail_buffer(binary, @width, height: @max_height, size: :VIPS_SIZE_DOWN),
         {:ok, webp} <- Image.write_to_buffer(image, ".webp[Q=#{@quality}]") do
      {:ok, webp}
    else
      {:error, _reason} -> {:error, :unprocessable}
    end
  end

  defp shrink({:error, _reason}), do: {:error, :not_found}

  @doc """
  The thumbnails folder of the library at `root`.

  ## Examples

      iex> cache_root("/library")
      "/library/.thumbs"

  """
  def cache_root(root), do: Path.join(root, ".thumbs")

  defp cache_file(root, relative_path, page, stamp),
    do: Path.join([cache_root(root), relative_path, "#{page_name(page)}@#{stamp}.webp"])

  defp page_name(nil), do: "image"
  defp page_name(page), do: URI.encode_www_form(page)
end
