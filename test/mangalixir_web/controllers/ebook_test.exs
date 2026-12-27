defmodule MangalixirWeb.EbookTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.AccountsFixtures
  import Mangalixir.ArchiveFixtures

  alias Mangalixir.AppSettings
  alias Mangalixir.MangaImports
  alias Mangalixir.Mangas

  @sections [
    {"cover.xhtml", ~s(<img src="cover.jpg"/>)},
    {"one.xhtml",
     ~s(<h1>One</h1><p id="p1">Text<script>alert\(1\)</script> <a href="two.xhtml#n1">note</a></p>)},
    {"two.xhtml", ~s(<h1>Two</h1><p id="n1">The note.</p>)}
  ]

  @nav """
  <html xmlns:epub="x"><body><nav epub:type="toc"><ol>
    <li><a href="one.xhtml">Chapter One</a></li><li><a href="two.xhtml#n1">Notes</a></li>
  </ol></nav></body></html>
  """

  setup {Mangalixir.LibraryFixtures, :tmp_library}

  setup do
    %{admin_conn: log_in_user(build_conn(), admin_user_fixture())}
  end

  defp novel_opts do
    [
      sections: @sections,
      images: ["cover.jpg"],
      metadata: "<dc:title>Neon Tide</dc:title><dc:language>en</dc:language>",
      manifest:
        ~s(<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>),
      entries: [{"OEBPS/nav.xhtml", @nav}]
    ]
  end

  defp novel!(attrs \\ %{}, opts \\ novel_opts()) do
    {:ok, manga} =
      %{"title" => "", "ebook_file" => epub_upload("Novel.epub", opts)}
      |> Map.merge(attrs)
      |> MangaImports.create_with_ebook()

    manga
  end

  defp page(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_fragment()

  defp one?(html, selector), do: html |> LazyHTML.query(selector) |> Enum.count() == 1

  defp hrefs(html, selector), do: html |> LazyHTML.query(selector) |> LazyHTML.attribute("href")

  describe "the manga page" do
    test "shows the description as it is written", %{conn: conn} do
      {:ok, manga} =
        Mangas.create_manga(%{"title" => "Dawn", "description" => "A town of_lamps.\n\nThe end."})

      assert conn
             |> page(~p"/mangas/#{manga}")
             |> LazyHTML.query("#manga-description")
             |> LazyHTML.text() == "A town of_lamps.\n\nThe end."
    end

    test "lists the contents instead of the pages", %{conn: conn} do
      manga = novel!()
      html = page(conn, ~p"/mangas/#{manga}")

      assert hrefs(html, "#manga-contents a") == [
               "/mangas/#{manga.id}/pages/2",
               "/mangas/#{manga.id}/pages/3#book-n1"
             ]

      refute one?(html, "#manga-pages-section")

      assert html |> LazyHTML.query("#manga-cover img") |> LazyHTML.attribute("src") == [
               "/thumbs/ebooks/Neon%20Tide.epub/OEBPS%2Fcover.jpg"
             ]

      assert html |> LazyHTML.query("#manga-page-count") |> LazyHTML.text() =~ "3 sections"
    end

    test "lists the sections of a book without contents", %{conn: conn} do
      manga = novel!(%{}, sections: [{"a.xhtml", "a"}, {"b.xhtml", "b"}])
      html = page(conn, ~p"/mangas/#{manga}")

      assert html |> LazyHTML.query("#manga-contents a") |> Enum.count() == 2
      assert one?(html, "#manga-cover .hero-book-open")
    end

    test "says when the file is gone", %{conn: conn, library: library} do
      manga = novel!()
      File.rm!(Path.join(library, manga.source_path))

      assert conn |> page(~p"/mangas/#{manga}") |> one?("#manga-contents-unavailable")
    end
  end

  describe "the reader" do
    test "shows a section as clean text", %{conn: conn} do
      manga = novel!()
      html = page(conn, ~p"/mangas/#{manga}/pages/2")

      assert one?(html, "#manga-reader[data-novel-reader][data-reading-page='2']")
      assert one?(html, "#reader-section[lang=en] p#book-p1")
      refute one?(html, "#reader-section script")

      assert hrefs(html, "#reader-section a") == ["/mangas/#{manga.id}/pages/3#book-n1"]
      assert hrefs(html, "#reader-previous-link") == ["/mangas/#{manga.id}/pages/1"]
      assert hrefs(html, "#reader-next-link") == ["/mangas/#{manga.id}/pages/3"]

      assert html |> LazyHTML.query("#reader-section-label") |> LazyHTML.text() =~
               "Chapter One · 2 of 3"

      assert one?(html, "#reader-contents a[aria-current=true][href$='/pages/2']")
      assert one?(html, "#reader-text-smaller")
      assert one?(html, "#reader-text-larger")
    end

    test "shows the illustrations from the book", %{conn: conn} do
      manga = novel!()
      html = page(conn, ~p"/mangas/#{manga}/pages/1")

      [src] = html |> LazyHTML.query("#reader-section img") |> LazyHTML.attribute("src")
      assert build_conn() |> get(src) |> response(200) == "image cover.jpg"
      refute one?(html, "#reader-previous-link")
    end

    test "sends back to the manga out of the book", %{conn: conn, library: library} do
      manga = novel!()

      for number <- ["0", "4", "-1", "x", "2x"] do
        assert conn |> get("/mangas/#{manga.id}/pages/#{number}") |> redirected_to() ==
                 ~p"/mangas/#{manga}"
      end

      File.rm!(Path.join(library, manga.source_path))
      assert conn |> get(~p"/mangas/#{manga}/pages/1") |> redirected_to() == ~p"/mangas/#{manga}"
    end

    test "goes on to the next volume and not to a chapter", %{conn: conn} do
      {:ok, series} = Mangas.create_original_series(%{name: "Neon Tide"})
      attrs = &%{"original_series_id" => "#{series.id}", "chapter_number" => &1, "title" => &2}

      first = novel!(attrs.("1", "Dawn"))

      {:ok, _chapter} =
        Mangas.create_manga(%{attrs.(2, "Chapter 2") | "original_series_id" => series.id})

      third = novel!(attrs.("3", "Dusk"))

      html = page(conn, ~p"/mangas/#{first}/pages/3")
      assert hrefs(html, "#reader-next-chapter-link") == ["/mangas/#{third.id}/pages/1"]

      assert html |> LazyHTML.query("#reader-next-chapter-title") |> LazyHTML.text() =~
               "Volume 3 - Dusk"

      assert conn |> page(~p"/mangas/#{first}") |> hrefs("#next-chapter-link") == [
               "/mangas/#{third.id}"
             ]
    end
  end

  describe "the ebooks page" do
    test "lists every ebook, light novel or not, and no manga of pages", %{conn: conn} do
      {:ok, series} = Mangas.create_original_series(%{name: "Neon"})
      ebook = novel!()
      light_novel = novel!(%{"title" => "Dusk", "type" => "light_novel"})

      volume =
        novel!(%{"original_series_id" => to_string(series.id), "chapter_number" => "1"})

      {:ok, manga} = Mangas.create_manga(%{"title" => "Dawn"})

      html = page(conn, ~p"/ebooks")

      assert Enum.all?([ebook, light_novel, volume], &one?(html, "#manga-#{&1.id}"))
      refute one?(html, "#manga-#{manga.id}")
      assert one?(html, ~s(.navbar-link[href="/ebooks"][aria-current="page"]))
    end

    test "says when there are no ebooks", %{conn: conn} do
      {:ok, _manga} = Mangas.create_manga(%{"title" => "Dawn"})

      assert conn |> page(~p"/ebooks") |> one?("#empty-ebooks")
    end

    test "is linked in the navbar only when it lists an ebook", %{
      conn: conn,
      admin_conn: admin_conn
    } do
      link = ~s(.navbar-link[href="/ebooks"])

      refute conn |> page(~p"/") |> one?(link)
      refute admin_conn |> page(~p"/admin/library") |> one?(link)

      novel!(%{"tags" => ["gore"]})

      assert conn |> page(~p"/") |> one?(link)
      assert admin_conn |> page(~p"/admin/library") |> one?(link)

      {:ok, _app_setting} = AppSettings.update_settings(%{blacklisted_tags: ["gore"]})

      refute conn |> page(~p"/") |> one?(link)
    end
  end

  describe "an original series" do
    setup do
      {:ok, series} = Mangas.create_original_series(%{name: "Neon Tide"})

      %{
        series: series,
        novel: novel!(%{"original_series_id" => "#{series.id}", "chapter_number" => "1"})
      }
    end

    test "with only novels shows them", %{conn: conn, novel: novel} do
      html = page(conn, ~p"/original-series/neon_tide")

      assert one?(html, "#manga-#{novel.id}")
      refute one?(html, "#series-view-original-chapters-link")
      assert one?(html, "#series-novels-count")
      refute one?(html, "#series-original-chapters-count")
    end

    test "lists its chapters and its novels apart", %{conn: conn, series: series, novel: novel} do
      {:ok, chapter} =
        Mangas.create_manga(%{
          "title" => "Chapter 1",
          "original_series_id" => series.id,
          "chapter_number" => 1
        })

      html = page(conn, ~p"/original-series/neon_tide")
      assert one?(html, "#manga-#{chapter.id}")
      refute one?(html, "#manga-#{novel.id}")

      assert hrefs(html, "#series-view-novels-link") == [
               "/original-series/neon_tide?view=novels"
             ]

      html = page(conn, ~p"/original-series/neon_tide?view=novels")
      assert one?(html, "#manga-#{novel.id}")
      refute one?(html, "#manga-#{chapter.id}")
      assert one?(html, "#series-view-original-chapters-link")

      assert html |> LazyHTML.query("#manga-#{novel.id} .badge") |> LazyHTML.text() =~ "Volume 1"
    end
  end

  describe "the admin" do
    test "uploads an EPUB", %{admin_conn: conn} do
      form = page(conn, ~p"/admin/mangas/new")
      assert one?(form, "#manga-ebook-file[type=file][accept*='.epub']")

      conn =
        post(conn, ~p"/admin/mangas", %{
          "manga" => %{"title" => "", "ebook_file" => epub_upload("Novel.epub", novel_opts())}
        })

      assert redirected_to(conn) == ~p"/admin"
      assert [%{title: "Neon Tide", format: "ebook"} = manga] = Mangas.list_mangas()

      html = page(conn, ~p"/admin")
      assert one?(html, "#admin-manga-link-#{manga.id} img")
    end

    test "gets the form back with a file that can't be read", %{admin_conn: conn} do
      conn =
        post(conn, ~p"/admin/mangas", %{
          "manga" => %{
            "title" => "Typed title",
            "ebook_file" => %{epub_upload("Novel.epub") | path: __ENV__.file}
          }
        })

      html = conn |> html_response(422) |> LazyHTML.from_fragment()

      assert one?(html, "#manga-title[value='Typed title']")
      assert html |> LazyHTML.query("#flash-error") |> LazyHTML.text() =~ "not a readable EPUB"
      assert Mangas.list_mangas() == []
    end

    test "hears about the DRM of a book", %{admin_conn: conn} do
      encryption =
        ~s(<encryption><CipherReference URI="OEBPS/chapter1.xhtml"/></encryption>)

      upload = epub_upload("Novel.epub", entries: [{"META-INF/encryption.xml", encryption}])
      conn = post(conn, ~p"/admin/mangas", %{"manga" => %{"ebook_file" => upload}})

      assert conn
             |> html_response(422)
             |> LazyHTML.from_fragment()
             |> LazyHTML.query("#flash-error")
             |> LazyHTML.text() =~ "DRM"
    end

    test "replaces the pages of a manga with an EPUB", %{admin_conn: conn} do
      {:ok, manga} = Mangas.create_manga(%{"title" => "Neon Tide"})

      conn =
        put(conn, ~p"/admin/mangas/#{manga}", %{
          "manga" => %{"title" => "Neon Tide", "ebook_file" => epub_upload("Novel.epub")}
        })

      assert redirected_to(conn) == ~p"/admin"
      assert %{format: "ebook"} = Mangas.get_manga!(manga.id)
    end

    test "keeps the pages when the new EPUB can't be read", %{admin_conn: conn} do
      manga = novel!()

      conn =
        put(conn, ~p"/admin/mangas/#{manga}", %{
          "manga" => %{
            "title" => "Other",
            "ebook_file" => %{epub_upload("Novel.epub") | path: __ENV__.file}
          }
        })

      assert html_response(conn, 422)
      assert %{title: "Neon Tide", files: files} = Mangas.get_manga!(manga.id)
      assert files == manga.files
    end

    test "can't identify a novel, whose providers only know doujinshi", %{admin_conn: conn} do
      manga = novel!()

      refute conn |> page(~p"/admin/mangas/#{manga}/edit") |> one?("#identify-manga-link")
    end

    test "imports the EPUBs of a folder", %{admin_conn: conn} do
      conn =
        post(conn, ~p"/admin/mangas/import", %{
          "manga_import" => %{"page_files" => [epub_upload("Novels/Neon Tide.epub")]}
        })

      assert redirected_to(conn) == ~p"/admin"
      assert [%{title: "Neon Tide", format: "ebook"}] = Mangas.list_mangas()
    end
  end
end
