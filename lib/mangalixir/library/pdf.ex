defmodule Mangalixir.Library.Pdf do
  @moduledoc """
  Reads the pages of a PDF with the poppler tools: `pdfinfo` counts them and
  `pdftoppm` renders each one as a JPEG the first time it is asked for.

  The rendered pages are kept in a cache folder, out of the library, by the
  path, size and date of the PDF, so a PDF that changes gets new pages. Set
  `:page_cache_path` to choose the folder; it defaults to one in the system
  temp folder. A page is rendered 1800 pixels on its long side.
  """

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
  `pages/1`, rendered once and then read from the cache.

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

  # sobelow_skip ["Traversal"]
  defp cached_page(path, number) do
    with {:ok, folder} <- cache_folder(path) do
      folder
      |> Path.join(page_name(number))
      |> read_or_render(path, number)
    end
  end

  # sobelow_skip ["Traversal"]
  defp read_or_render(cached, path, number) do
    case File.read(cached) do
      {:ok, binary} -> {:ok, binary}
      {:error, _reason} -> render(path, number, cached)
    end
  end

  # sobelow_skip ["CI.System", "Traversal"]
  defp render(path, number, cached) do
    prefix = "#{cached}.#{System.unique_integer([:positive])}"

    "pdftoppm"
    |> System.cmd(render_args(path, number, prefix), stderr_to_stdout: true)
    |> rendered(prefix <> ".jpg", cached)
  end

  defp render_args(path, number, prefix) do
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
      path,
      prefix
    ]
  end

  # sobelow_skip ["Traversal"]
  defp rendered({_output, 0}, output_file, cached) do
    with :ok <- File.rename(output_file, cached) do
      File.read(cached)
    end
  end

  # sobelow_skip ["Traversal"]
  defp rendered({_output, _status}, output_file, _cached) do
    File.rm(output_file)
    {:error, :not_found}
  end

  # sobelow_skip ["Traversal"]
  defp cache_folder(path) do
    with {:ok, %File.Stat{size: size, mtime: mtime}} <- File.stat(path, time: :posix),
         folder = Path.join(cache_root(), cache_key(path, size, mtime)),
         :ok <- File.mkdir_p(folder) do
      {:ok, folder}
    end
  end

  defp cache_key(path, size, mtime) do
    :sha256
    |> :crypto.hash("#{path}\n#{size}\n#{mtime}")
    |> Base.encode16(case: :lower)
  end

  @doc """
  The folder that keeps the rendered pages.

  ## Examples

      iex> cache_root()
      "/tmp/mangalixir-page-cache"

  """
  def cache_root do
    Application.get_env(:mangalixir, :page_cache_path) ||
      Path.join(System.tmp_dir!(), "mangalixir-page-cache")
  end
end
