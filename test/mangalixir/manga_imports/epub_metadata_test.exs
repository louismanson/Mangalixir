defmodule Mangalixir.MangaImports.EpubMetadataTest do
  use ExUnit.Case, async: true

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.Library.Epub
  alias Mangalixir.MangaImports.EpubMetadata

  setup do
    path =
      Path.join(System.tmp_dir!(), "mangalixir-metadata-#{System.unique_integer([:positive])}")

    on_exit(fn -> File.rm_rf!(path) end)
    %{path: path}
  end

  defp parse(path, opts) do
    {:ok, epub} = path |> write_epub!(opts) |> Epub.open()
    EpubMetadata.parse(epub)
  end

  test "reads a light novel", %{path: path} do
    assert parse(path,
             metadata: """
             <dc:title>Neon Tide, Vol. 2</dc:title>
             <dc:creator opf:role="aut">Mina Fox</dc:creator>
             <dc:creator opf:role="ill">Sol River</dc:creator>
             <dc:creator opf:role="trl">Kai Stone</dc:creator>
             <dc:language>es-ES</dc:language><dc:subject>Fantasy</dc:subject>
             <dc:description>&lt;p&gt;A &lt;b&gt;tide&lt;/b&gt;.&lt;/p&gt;</dc:description>
             """
           ) == %{
             title: "Neon Tide, Vol. 2",
             artists: ["Mina Fox", "Sol River"],
             language: ["spanish"],
             tags: ["Fantasy"],
             description: "A tide.",
             types: ["light novel"],
             chapter_number: Decimal.new("2")
           }
  end

  test "keeps the paragraphs of the description", %{path: path} do
    description = "<div><p>Mina&#8217;s tide &amp; <i>hers</i>.</p>  <p>One<br/>two</p></div>"

    assert %{description: "Mina’s tide & hers.\n\nOne\ntwo"} =
             parse(path,
               metadata: "<dc:description><![CDATA[#{description}]]></dc:description>"
             )

    assert %{description: "No tags, 3 < 4"} =
             parse(path, metadata: "<dc:description>No tags, 3 &lt; 4</dc:description>")
  end

  test "takes the number of the collection over the one in the title", %{path: path} do
    assert %{chapter_number: number} =
             parse(path,
               metadata: """
               <dc:title>Neon Tide: Part 2 Volume 1</dc:title>
               <meta name="calibre:series" content="Neon Tide"/>
               <meta name="calibre:series_index" content="5"/>
               """
             )

    assert Decimal.equal?(number, 5)
  end

  test "a book without metadata is still a light novel", %{path: path} do
    assert parse(path, []) == %{types: ["light novel"]}
  end

  test "a fixed layout is no light novel", %{path: path} do
    refute path
           |> parse(
             sections: [{"1.xhtml", ~s(<img src="1.jpg"/>)}],
             images: ["1.jpg"],
             metadata: ~s(<meta name="fixed-layout" content="true"/>)
           )
           |> Map.has_key?(:types)
  end

  test "leaves out values the catalog can't hold", %{path: path} do
    refute path
           |> parse(metadata: "<dc:subject>#{String.duplicate("a", 256)}</dc:subject>")
           |> Map.has_key?(:tags)
  end
end
