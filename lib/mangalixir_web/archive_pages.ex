defmodule MangalixirWeb.ArchivePages do
  @moduledoc """
  Serves the pages of the CBZ, ZIP and PDF mangas of the library, at the URL
  of the archive followed by the page: `/uploads/Book.cbz/001.jpg`.

  It goes before the `Plug.Static` of the library, which serves every other
  file under the same prefix and would refuse the page names it can't take
  as file names.
  """

  @behaviour Plug

  import Plug.Conn

  alias Mangalixir.Library
  alias Mangalixir.Library.Archive
  alias Plug.Router.Utils

  @impl Plug
  def init(opts), do: opts |> Keyword.fetch!(:at) |> Utils.split()

  @impl Plug
  def call(%Plug.Conn{method: method, path_info: path_info} = conn, at)
      when method in ["GET", "HEAD"] do
    path_info
    |> List.starts_with?(at)
    |> archive_page(Enum.drop(path_info, length(at)))
    |> serve(conn)
  end

  def call(conn, _at), do: conn

  # The archive is the first segment named like one, and the rest is the page.
  defp archive_page(false = _under_prefix?, _segments), do: nil

  defp archive_page(true = _under_prefix?, segments) do
    segments
    |> Enum.drop(-1)
    |> Enum.find_index(&Archive.archive_file?/1)
    |> split_page(segments)
  end

  defp split_page(nil, _segments), do: nil

  # The segments of `path_info` are still percent-encoded, as `Plug.Static`
  # expects them.
  defp split_page(index, segments) do
    {archive, page} =
      segments
      |> Enum.map(&URI.decode/1)
      |> Enum.split(index + 1)

    archive
    |> Path.join()
    |> Library.absolute_path()
    |> archive_file(Enum.join(page, "/"))
  end

  # sobelow_skip ["Traversal"]
  defp archive_file({:ok, path}, page) do
    case File.stat(path, time: :posix) do
      {:ok, %File.Stat{type: :regular} = stat} -> {path, stat, page}
      _missing_or_folder -> nil
    end
  end

  defp archive_file(:error, _page), do: nil

  # Anything that is not the page of an archive goes on to `Plug.Static`.
  defp serve(nil, conn), do: conn

  defp serve({path, stat, page}, conn) do
    etag = etag(path, stat, page)

    conn
    |> get_req_header("if-none-match")
    |> Enum.member?(etag)
    |> send_page(conn, path, page, etag)
    |> halt()
  end

  defp send_page(true = _fresh?, conn, _path, _page, etag) do
    conn
    |> put_resp_header("etag", etag)
    |> send_resp(304, "")
  end

  defp send_page(false = _fresh?, conn, path, page, etag) do
    path
    |> Archive.read_page(page)
    |> page_response(conn, page, etag)
  end

  # `Archive.read_page/2` only reads images, so the type is always an image
  # type, and nosniff keeps the browser from taking it for anything else.
  # sobelow_skip ["XSS.SendResp", "XSS.ContentType"]
  defp page_response({:ok, binary}, conn, page, etag) do
    conn
    |> put_resp_content_type(MIME.from_path(page), nil)
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("cache-control", "public")
    |> put_resp_header("etag", etag)
    |> send_resp(200, binary)
  end

  defp page_response({:error, _reason}, conn, _page, _etag), do: send_resp(conn, 404, "")

  defp etag(path, %File.Stat{size: size, mtime: mtime}, page) do
    :sha256
    |> :crypto.hash("#{path}\n#{size}\n#{mtime}\n#{page}")
    |> Base.encode16(case: :lower)
    |> binary_part(0, 32)
    |> then(&~s("#{&1}"))
  end
end
