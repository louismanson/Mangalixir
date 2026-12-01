defmodule Mangalixir.ArchiveFixtures do
  @moduledoc """
  CBZ, EPUB and PDF files for the tests of the archive mangas.
  """

  @doc """
  Writes a CBZ at `path` with `entries`, a list of `{name, contents}`.
  """
  def write_cbz!(path, entries) do
    File.mkdir_p!(Path.dirname(path))

    {:ok, {_name, zip}} =
      path
      |> Path.basename()
      |> String.to_charlist()
      |> :zip.create(Enum.map(entries, fn {name, data} -> {String.to_charlist(name), data} end), [
        :memory
      ])

    File.write!(path, zip)
    path
  end

  @doc """
  Writes an EPUB at `path`, with its package in `OEBPS/`. The options are:

    * `:sections`, the `{name, body}` of its documents, in reading order;
    * `:images`, the names of its images;
    * `:metadata`, more XML for the metadata of the package;
    * `:manifest`, more XML for its manifest;
    * `:spine`, more attributes for its spine;
    * `:entries`, more `{name, contents}` for the zip, which replace the ones
      of the same name.
  """
  def write_epub!(path, opts \\ []) do
    sections = Keyword.get(opts, :sections, [{"chapter1.xhtml", "<p>Once upon a time.</p>"}])
    images = Keyword.get(opts, :images, [])

    entries =
      %{
        "mimetype" => "application/epub+zip",
        "META-INF/container.xml" => """
        <?xml version="1.0"?>
        <container xmlns="urn:oasis:names:tc:opendocument:xmlns:container" version="1.0">
          <rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
        </container>
        """,
        "OEBPS/content.opf" => epub_package(sections, images, opts)
      }
      |> Map.merge(
        Map.new(sections, fn {name, body} -> {"OEBPS/#{name}", epub_document(body)} end)
      )
      |> Map.merge(Map.new(images, &{"OEBPS/#{&1}", "image #{&1}"}))
      |> Map.merge(Map.new(Keyword.get(opts, :entries, [])))

    write_cbz!(path, Enum.to_list(entries))
  end

  defp epub_package(sections, images, opts) do
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <package xmlns="http://www.idpf.org/2007/opf" xmlns:opf="http://www.idpf.org/2007/opf" version="3.0">
      <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">#{opts[:metadata]}</metadata>
      <manifest>
        #{Enum.map_join(sections, fn {name, _body} -> ~s(<item id="#{epub_id(name)}" href="#{URI.encode(name)}" media-type="application/xhtml+xml"/>) end)}
        #{Enum.map_join(images, &~s(<item id="#{epub_id(&1)}" href="#{URI.encode(&1)}" media-type="#{MIME.from_path(&1)}"/>))}
        #{opts[:manifest]}
      </manifest>
      <spine #{opts[:spine]}>
        #{Enum.map_join(sections, fn {name, _body} -> ~s(<itemref idref="#{epub_id(name)}"/>) end)}
      </spine>
    </package>
    """
  end

  defp epub_id(name), do: String.replace(name, ~r/[^a-zA-Z0-9]/, "-")

  defp epub_document(body) do
    """
    <?xml version="1.0" encoding="utf-8"?>
    <!DOCTYPE html>
    <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
      <head><title/><link rel="stylesheet" href="style.css"/></head>
      <body>#{body}</body>
    </html>
    """
  end

  @doc """
  The upload of an EPUB, with the options of `write_epub!/2`.
  """
  def epub_upload(filename, opts \\ []) do
    folder =
      Path.join(System.tmp_dir!(), "mangalixir-epub-#{System.unique_integer([:positive])}")

    ExUnit.Callbacks.on_exit(fn -> File.rm_rf!(folder) end)

    %Plug.Upload{
      path: write_epub!(Path.join(folder, "upload"), opts),
      filename: filename,
      content_type: "application/epub+zip"
    }
  end

  @doc """
  Writes a PDF at `path` with `page_count` blank pages.
  """
  def write_pdf!(path, page_count) do
    File.mkdir_p!(Path.dirname(path))

    page_ids = Enum.map(1..page_count, &(&1 + 2))

    objects =
      [
        "<< /Type /Catalog /Pages 2 0 R >>",
        "<< /Type /Pages /Kids [#{Enum.map_join(page_ids, " ", &"#{&1} 0 R")}] /Count #{page_count} >>"
      ] ++
        Enum.map(page_ids, fn _id -> "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 300] >>" end)

    {body, offsets} =
      objects
      |> Enum.with_index(1)
      |> Enum.reduce({"%PDF-1.4\n", []}, fn {object, id}, {body, offsets} ->
        {body <> "#{id} 0 obj\n#{object}\nendobj\n", [byte_size(body) | offsets]}
      end)

    size = length(objects) + 1

    xref =
      offsets
      |> Enum.reverse()
      |> Enum.map_join(&(String.pad_leading("#{&1}", 10, "0") <> " 00000 n \n"))

    File.write!(
      path,
      body <>
        "xref\n0 #{size}\n0000000000 65535 f \n" <>
        xref <>
        "trailer\n<< /Size #{size} /Root 1 0 R >>\nstartxref\n#{byte_size(body)}\n%%EOF\n"
    )

    path
  end
end
