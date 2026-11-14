defmodule Mangalixir.ArchiveFixtures do
  @moduledoc """
  CBZ and PDF files for the tests of the archive mangas.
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
