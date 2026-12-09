defmodule Mangalixir.Library.Pdf do
  @moduledoc """
  Reads the pages of a PDF with the poppler tools: `pdfinfo` counts them and
  `pdftoppm` renders each one as a JPEG the first time it is asked for.

  The rendered pages are kept in the library, in `.pages/`, which mirrors it
  as `.thumbs/` does, see `Mangalixir.Library.Cache`: the pages of
  `Naruto/Book.pdf` are under `.pages/Naruto/Book.pdf/`, named after their
  number and the size and date of the PDF, so a PDF that changes gets new
  pages. A page is rendered 1800 pixels on its long side.
  """

  alias Mangalixir.Library
  alias Mangalixir.Library.Cache

  @page_size 1800
  @jpeg_quality 85

  @doc """
  True when the poppler tools are installed.

  ## Examples

      iex> available?()
      true

  """
  def available?, do: Enum.all?(~w(pdfinfo pdftoppm), &System.find_executable/1)

  @doc """
  The pages of the PDF at the absolute `path`.

  ## Examples

      iex> pages("/library/Book.pdf")
      {:ok, ["1.jpg", "2.jpg"]}

      iex> pages("/library/broken.pdf")
      {:error, "not a readable PDF (Syntax Error: Couldn't find trailer dictionary)"}

  """
  def pages(path), do: pages(available?(), path)

  defp pages(false = _available?, _path),
    do: {:error, "PDFs need pdfinfo and pdftoppm (poppler-utils), which are not installed"}

  # sobelow_skip ["CI.System"]
  defp pages(true = _available?, path) do
    "pdfinfo"
    |> System.cmd([path], stderr_to_stdout: true)
    |> page_count()
    |> page_names()
  end

  defp page_count({output, 0}) do
    case Regex.run(~r/^Pages:\s+(\d+)/m, output, capture: :all_but_first) do
      [count] -> {:ok, String.to_integer(count)}
      nil -> {:error, "pdfinfo did not report the pages of the PDF"}
    end
  end

  defp page_count({output, _status}), do: {:error, "not a readable PDF (#{String.trim(output)})"}

  defp page_names({:ok, count}), do: {:ok, Enum.map(1..count//1, &page_name/1)}
  defp page_names(error), do: error

  defp page_name(number), do: "#{number}.jpg"

  @doc """
  The JPEG of a page of the PDF at the absolute `path`, by its name in
  `pages/1`, rendered once, `pdftoppm` writing it to its output, and then read
  from the cache.

  ## Examples

      iex> render_page("/library/Book.pdf", "1.jpg")
      {:ok, <<255, 216, 255, ...>>}

      iex> render_page("/library/Book.pdf", "cover.jpg")
      {:error, :not_found}

  """
  def render_page(path, page) do
    case Integer.parse(page) do
      {number, ".jpg"} when number > 0 -> cached_page(path, number)
      _not_a_page -> {:error, :not_found}
    end
  end

  defp cached_page(path, number) do
    with {:ok, stamp} <- Cache.stamp(path) do
      path
      |> cache_file(number, stamp)
      |> Cache.fetch(fn -> render(path, number) end)
    end
  end

  defp cache_file(path, number, stamp) do
    root = Library.root()

    Path.join([cache_root(root), Path.relative_to(path, root), "#{number}@#{stamp}.jpg"])
  end

  # sobelow_skip ["CI.System"]
  defp render(path, number) do
    "pdftoppm"
    |> System.cmd(render_args(path, number))
    |> rendered()
  end

  defp render_args(path, number) do
    [
      "-f",
      to_string(number),
      "-l",
      to_string(number),
      "-scale-to",
      to_string(@page_size),
      "-jpeg",
      "-jpegopt",
      "quality=#{@jpeg_quality}",
      "-singlefile",
      path
    ]
  end

  defp rendered({jpeg, 0 = _status}), do: {:ok, jpeg}
  defp rendered({_output, _status}), do: {:error, :not_found}

  @doc """
  The folder that keeps the rendered pages, in the library folder `root`.

  ## Examples

      iex> cache_root("/library")
      "/library/.pages"

  """
  def cache_root(root), do: Path.join(root, ".pages")
end
