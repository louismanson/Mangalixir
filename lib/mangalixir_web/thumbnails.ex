defmodule MangalixirWeb.Thumbnails do
  @moduledoc """
  Serves the thumbnails of the library images at the path they have under
  `/uploads`, after the prefix of the thumbnails: the thumbnail of
  `/uploads/Book.cbz/001.jpg` is `/thumbs/Book.cbz/001.jpg`. See
  `Mangalixir.Library.Thumbnail`.

  An image that can't be made smaller redirects to itself, so it still shows.
  """

  @behaviour Plug

  import Plug.Conn

  alias Mangalixir.Library.Thumbnail
  alias MangalixirWeb.ArchivePages
  alias Plug.Router.Utils

  @doc """
  Takes the prefix the thumbnails are served at, `:at`.

  ## Examples

      iex> init(at: "/thumbs")
      ["thumbs"]

  """
  @impl Plug
  def init(opts), do: opts |> Keyword.fetch!(:at) |> Utils.split()

  @doc """
  Serves the thumbnail of an image and halts, with the stamp of its source as
  its ETag. Anything else goes on.

  ## Examples

      plug MangalixirWeb.Thumbnails, at: "/thumbs"

  """
  @impl Plug
  def call(%Plug.Conn{method: method, path_info: path_info} = conn, at)
      when method in ["GET", "HEAD"] do
    path_info
    |> List.starts_with?(at)
    |> thumbnail(Enum.drop(path_info, length(at)), conn)
  end

  def call(conn, _at), do: conn

  defp thumbnail(false = _under_prefix?, _segments, conn), do: conn

  defp thumbnail(true = _under_prefix?, segments, conn) do
    {relative_path, page} = ArchivePages.locate(segments)

    relative_path
    |> Thumbnail.fetch(page)
    |> respond(conn, segments)
    |> halt()
  end

  defp respond({:ok, webp, stamp}, conn, _segments) do
    etag = ~s("#{stamp}")

    conn
    |> put_resp_header("etag", etag)
    |> put_resp_header("cache-control", "public, max-age=86400")
    |> send_thumbnail(etag in get_req_header(conn, "if-none-match"), webp)
  end

  defp respond({:error, :unprocessable}, conn, segments) do
    conn
    |> put_resp_header("location", Enum.join(["/uploads" | segments], "/"))
    |> send_resp(302, "")
  end

  defp respond({:error, :not_found}, conn, _segments), do: send_resp(conn, 404, "")

  defp send_thumbnail(conn, true = _fresh?, _webp), do: send_resp(conn, 304, "")

  # sobelow_skip ["XSS.SendResp", "XSS.ContentType"]
  defp send_thumbnail(conn, false = _fresh?, webp) do
    conn
    |> put_resp_content_type("image/webp", nil)
    |> put_resp_header("x-content-type-options", "nosniff")
    |> send_resp(200, webp)
  end
end
