defmodule Mangalixir.Library.EpubTest do
  use ExUnit.Case, async: true

  import Mangalixir.ArchiveFixtures

  alias Mangalixir.Library.Archive
  alias Mangalixir.Library.Epub

  setup do
    folder = Path.join(System.tmp_dir!(), "mangalixir-epub-#{System.unique_integer([:positive])}")
    File.mkdir_p!(folder)
    on_exit(fn -> File.rm_rf!(folder) end)

    %{path: Path.join(folder, "Novel.epub")}
  end

  defp open!(path, opts) do
    {:ok, epub} = path |> write_epub!(opts) |> Epub.open()
    epub
  end

  defp section!(epub, number) do
    {:ok, html} =
      Epub.section(epub, number,
        image_url: &"/img/#{&1}",
        section_url: fn section, anchor -> "/read/#{section}##{anchor}" end
      )

    html
  end

  @sections [
    {"Text/cover.xhtml",
     ~s(<svg xmlns:xlink="x"><image xlink:href="../Images/front.jpg"/></svg>)},
    {"Text/chapter 1.xhtml", "<h1>One</h1>"},
    {"Text/chapter2.xhtml", "<h1>Two</h1>"}
  ]

  describe "open/1" do
    test "reads the documents of the spine in order", %{path: path} do
      epub = open!(path, sections: @sections)

      assert epub.layout == "ebook"

      assert epub.sections == [
               "OEBPS/Text/cover.xhtml",
               "OEBPS/Text/chapter 1.xhtml",
               "OEBPS/Text/chapter2.xhtml"
             ]
    end

    test "leaves out what is not in the reading order", %{path: path} do
      package = """
      <package><manifest>
        <item id="a" href="a.xhtml" media-type="application/xhtml+xml"/>
        <item id="b" href="b.xhtml" media-type="application/xhtml+xml"/>
        <item id="gone" href="gone.xhtml" media-type="application/xhtml+xml"/>
        <item id="pic" href="pic.jpg" media-type="image/jpeg"/>
      </manifest><spine>
        <itemref idref="a"/><itemref idref="b" linear="no"/>
        <itemref idref="gone"/><itemref idref="pic"/><itemref idref="unknown"/>
      </spine></package>
      """

      epub =
        open!(path,
          sections: [{"a.xhtml", "a"}, {"b.xhtml", "b"}],
          images: ["pic.jpg"],
          entries: [{"OEBPS/content.opf", package}]
        )

      assert epub.sections == ["OEBPS/a.xhtml"]
    end

    test "reads a fixed layout as images", %{path: path} do
      epub =
        open!(path,
          sections: [
            {"p1.xhtml", ~s(<img src="i/1.jpg"/>)},
            {"p2.xhtml", ~s(<svg><image xlink:href="i/2.jpg"/></svg>)}
          ],
          images: ["i/1.jpg", "i/2.jpg"],
          metadata: ~s(<meta property="rendition:layout">pre-paginated</meta>)
        )

      assert epub.layout == "images"
      assert Epub.pages(epub) == ["OEBPS/i/1.jpg", "OEBPS/i/2.jpg"]
      assert Archive.pages(path) == {:ok, ["OEBPS/i/1.jpg", "OEBPS/i/2.jpg"]}
      assert Archive.layout(path) == "images"
      assert Archive.cover(path) == nil
      assert Archive.read_page(path, "OEBPS/i/1.jpg") == {:ok, "image i/1.jpg"}
    end

    test "refuses a book whose documents are encrypted", %{path: path} do
      write_epub!(path,
        entries: [{"META-INF/encryption.xml", encryption("OEBPS/chapter1.xhtml")}]
      )

      assert Epub.open(path) == {:error, :drm}
      assert {:error, "the book is protected with DRM"} = Archive.pages(path)
    end

    test "takes a book that only scrambles its fonts", %{path: path} do
      write_epub!(path, entries: [{"META-INF/encryption.xml", encryption("OEBPS/font.otf")}])

      assert {:ok, %Epub{}} = Epub.open(path)
    end

    test "refuses what is not an EPUB", %{path: path} do
      File.write!(path, "not a zip")
      assert Epub.open(path) == {:error, :not_epub}

      write_cbz!(path, [{"01.png", "page"}])
      assert Epub.open(path) == {:error, :not_epub}

      write_epub!(path, entries: [{"OEBPS/content.opf", "<package"}])
      assert Epub.open(path) == {:error, :not_epub}

      write_epub!(path, sections: [])
      assert Epub.open(path) == {:error, :no_sections}
    end

    test "refuses a package that declares entities", %{path: path} do
      secret = Path.join(Path.dirname(path), "secret.txt")
      File.write!(secret, "secret")

      write_epub!(path,
        entries: [
          {"OEBPS/content.opf",
           ~s(<!DOCTYPE p [<!ENTITY x SYSTEM "file://#{secret}">]><package><title>&x;</title></package>)}
        ]
      )

      assert Epub.open(path) == {:error, :not_epub}
    end

    defp encryption(uri) do
      """
      <encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
        <EncryptedData><CipherData><CipherReference URI="#{uri}"/></CipherData></EncryptedData>
      </encryption>
      """
    end
  end

  describe "cover/1" do
    test "is the one EPUB 3 names", %{path: path} do
      manifest =
        ~s(<item id="c" href="Images/c.png" media-type="image/png" properties="cover-image"/>)

      epub =
        open!(path,
          images: ["a.jpg"],
          manifest: manifest,
          entries: [{"OEBPS/Images/c.png", "c"}]
        )

      assert Epub.cover(epub) == "OEBPS/Images/c.png"
      assert Archive.cover(path) == "OEBPS/Images/c.png"
    end

    test "is the one EPUB 2 names", %{path: path} do
      epub =
        open!(path,
          images: ["a.jpg", "b.jpg"],
          metadata: ~s(<meta name="cover" content="b-jpg"/>)
        )

      assert Epub.cover(epub) == "OEBPS/b.jpg"
    end

    test "is the first image of the book when it names none", %{path: path} do
      assert path |> open!(sections: @sections, images: ["Images/front.jpg"]) |> Epub.cover() ==
               "OEBPS/Images/front.jpg"

      assert path |> open!([]) |> Epub.cover() == nil
    end
  end

  describe "toc/1" do
    test "reads the navigation document of EPUB 3", %{path: path} do
      nav = """
      <html xmlns:epub="x"><head><title/></head><body>
      <nav epub:type="landmarks"><ol><li><a href="cover.xhtml">Wrong</a></li></ol></nav>
      <nav epub:type="toc"><ol>
        <li><a href="chapter%201.xhtml">Chapter <b>One</b></a>
          <ol><li><a href="chapter2.xhtml#part">Part</a></li></ol></li>
        <li><a href="missing.xhtml">Missing</a></li>
      </ol></nav></body></html>
      """

      epub =
        open!(path,
          sections: @sections,
          manifest:
            ~s(<item id="nav" href="Text/nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>),
          entries: [{"OEBPS/Text/nav.xhtml", nav}]
        )

      assert Epub.toc(epub) == [
               %{title: "Chapter One", section: 2, anchor: nil, depth: 0},
               %{title: "Part", section: 3, anchor: "part", depth: 1}
             ]
    end

    test "reads the NCX of EPUB 2, with its DOCTYPE", %{path: path} do
      ncx = """
      <?xml version="1.0"?>
      <!DOCTYPE ncx PUBLIC "-//NISO//DTD ncx 2005-1//EN" "http://www.daisy.org/z3986/2005/ncx-2005-1.dtd">
      <ncx><navMap>
        <navPoint><navLabel><text>One</text></navLabel><content src="Text/chapter%201.xhtml"/>
          <navPoint><navLabel><text>Part</text></navLabel><content src="Text/chapter2.xhtml#p"/></navPoint>
        </navPoint>
      </navMap></ncx>
      """

      epub =
        open!(path,
          sections: @sections,
          spine: ~s(toc="ncx"),
          manifest: ~s(<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>),
          entries: [{"OEBPS/toc.ncx", ncx}]
        )

      assert Epub.toc(epub) == [
               %{title: "One", section: 2, anchor: nil, depth: 0},
               %{title: "Part", section: 3, anchor: "p", depth: 1}
             ]
    end

    test "is empty without one", %{path: path} do
      assert path |> open!(sections: @sections) |> Epub.toc() == []
    end

    test "titles the sections after their entry or the one before" do
      toc = [%{title: "One", section: 2, anchor: nil, depth: 0}]

      assert Epub.section_title(toc, 1) == nil
      assert Epub.section_title(toc, 2) == "One"
      assert Epub.section_title(toc, 5) == "One"
    end
  end

  describe "section/3" do
    test "points the images and links to the app", %{path: path} do
      body = """
      <p><a href="chapter2.xhtml#note 1">2</a> <a href="#here">here</a>
      <a href="gone.xhtml">gone</a> <img src="../Images/front.jpg"/><img src="missing.jpg"/></p>
      """

      epub =
        open!(path,
          sections: [{"Text/a.xhtml", body}, {"Text/chapter2.xhtml", "two"}],
          images: ["Images/front.jpg"]
        )

      html = epub |> section!(1) |> LazyHTML.from_fragment()

      assert LazyHTML.attribute(LazyHTML.query(html, "a"), "href") == [
               "/read/2#note 1",
               "/read/1#here"
             ]

      assert LazyHTML.attribute(LazyHTML.query(html, "img"), "src") == [
               "/img/OEBPS/Images/front.jpg"
             ]

      assert LazyHTML.text(html) =~ "gone"
    end

    test "is not found out of the book", %{path: path} do
      assert {:error, :not_found} =
               path |> open!([]) |> Epub.section(2, image_url: & &1, section_url: &{&1, &2})
    end
  end

  describe "metadata/1" do
    test "reads the package of EPUB 3 and of EPUB 2", %{path: path} do
      assert path
             |> open!(
               metadata: """
               <dc:title>Neon  Tide</dc:title>
               <dc:creator id="a">Mina Fox</dc:creator>
               <meta refines="#a" property="role">aut</meta>
               <dc:creator opf:role="trl">Sol River</dc:creator>
               <dc:language>en-US</dc:language><dc:subject>Fantasy</dc:subject>
               <meta property="belongs-to-collection" id="s">Neon</meta>
               <meta refines="#s" property="group-position">3</meta>
               """
             )
             |> Epub.metadata() == %{
               title: "Neon Tide",
               creators: [
                 %{name: "Mina Fox", role: "aut"},
                 %{name: "Sol River", role: "trl"}
               ],
               language: "en-US",
               description: "",
               subjects: ["Fantasy"],
               series_index: "3"
             }

      assert %{series_index: "2.0"} =
               path
               |> open!(
                 metadata:
                   ~s(<meta name="calibre:series" content="Neon"/><meta name="calibre:series_index" content="2.0"/>)
               )
               |> Epub.metadata()

      assert %{series_index: nil} =
               path
               |> open!(metadata: ~s(<meta name="calibre:series_index" content="1.0"/>))
               |> Epub.metadata()
    end
  end

  describe "resolve/2" do
    test "stays inside the book" do
      assert Epub.resolve("OEBPS/a.xhtml", "../../../etc/passwd") == {"etc/passwd", nil}
      assert Epub.resolve("a.xhtml", "b%20c.xhtml#x%20y") == {"b c.xhtml", "x y"}
      assert Epub.resolve("a.xhtml", "100%.xhtml") == {"100%.xhtml", nil}
      assert Epub.resolve("a.xhtml", "//evil.example/x") == nil
      assert Epub.resolve("a.xhtml", " JavaScript:alert(1)") == nil
    end
  end
end
