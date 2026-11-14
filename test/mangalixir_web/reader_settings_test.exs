defmodule MangalixirWeb.ReaderSettingsTest do
  use MangalixirWeb.ConnCase, async: true

  alias Mangalixir.AppSettings
  alias Mangalixir.Mangas

  setup do
    {:ok, manga} =
      Mangas.create_manga(%{
        title: "Five Pages",
        files: Enum.map(1..5, &"/uploads/page-#{&1}.jpg")
      })

    %{manga: manga}
  end

  defp read(conn, manga, page), do: document(conn, ~p"/mangas/#{manga}/pages/#{page}")

  defp document(conn, path) do
    conn
    |> get(path)
    |> html_response(200)
    |> LazyHTML.from_document()
  end

  # The page numbers of each spread of the manga gallery, in document order.
  defp gallery_spreads(html) do
    html
    |> LazyHTML.query("#manga-pages .spread")
    |> Enum.map(fn spread ->
      spread
      |> LazyHTML.query(".spread-blank, figure")
      |> Enum.map(&gallery_item/1)
    end)
  end

  defp gallery_item(item) do
    case LazyHTML.attribute(item, "id") do
      ["manga-page-" <> number] -> String.to_integer(number)
      _blank -> :blank
    end
  end

  defp count(html, selector) do
    html
    |> LazyHTML.query(selector)
    |> Enum.count()
  end

  defp href(html, id) do
    html
    |> LazyHTML.query_by_id(id)
    |> LazyHTML.attribute("href")
  end

  describe "reading direction" do
    test "reads right to left by default", %{conn: conn, manga: manga} do
      html = read(conn, manga, 2)

      assert count(html, "#reader-nav[dir=rtl]") == 1
      assert count(html, "#reader-spread[dir=rtl]") == 1
      assert count(html, "#reader-page-rule[dir=rtl]") == 1
      assert count(html, "#reader-next-link[aria-keyshortcuts=ArrowLeft]") == 1
      assert count(html, "#reader-previous-link[aria-keyshortcuts=ArrowRight]") == 1
      assert count(html, "#reader-next-link .hero-arrow-left") == 1
    end

    test "reads left to right when set", %{conn: conn, manga: manga} do
      {:ok, _settings} = AppSettings.update_settings(%{reader_direction: "ltr"})

      html = read(conn, manga, 2)

      assert count(html, "#reader-nav[dir=ltr]") == 1
      assert count(html, "#reader-spread[dir=ltr]") == 1
      assert count(html, "#reader-page-rule[dir=ltr]") == 1
      assert count(html, "#reader-next-link[aria-keyshortcuts=ArrowRight]") == 1
      assert count(html, "#reader-previous-link[aria-keyshortcuts=ArrowLeft]") == 1
      assert count(html, "#reader-next-link .hero-arrow-right") == 1
    end
  end

  describe "page mode" do
    test "shows one page at a time by default", %{conn: conn, manga: manga} do
      html = read(conn, manga, 2)

      assert count(html, "#reader-spread img") == 1
      assert count(html, "#reader-page-image-2") == 1
      assert href(html, "reader-previous-link") == [~p"/mangas/#{manga}/pages/1"]
      assert href(html, "reader-next-link") == [~p"/mangas/#{manga}/pages/3"]
    end

    test "shows the first page alone in double mode", %{conn: conn, manga: manga} do
      {:ok, _settings} = AppSettings.update_settings(%{reader_page_mode: "double"})

      html = read(conn, manga, 1)

      assert count(html, "#reader-spread img") == 1
      assert count(html, "#reader-previous-disabled") == 1
      assert href(html, "reader-next-link") == [~p"/mangas/#{manga}/pages/2"]
    end

    test "pairs an even page with the next odd page in double mode", %{
      conn: conn,
      manga: manga
    } do
      {:ok, _settings} = AppSettings.update_settings(%{reader_page_mode: "double"})

      for page <- [2, 3] do
        html = read(conn, manga, page)

        assert count(html, "#reader-page-image-2") == 1
        assert count(html, "#reader-page-image-3") == 1
        assert count(html, "#reader-page-rule a.is-current") == 2
        assert href(html, "reader-previous-link") == [~p"/mangas/#{manga}/pages/1"]
        assert href(html, "reader-next-link") == [~p"/mangas/#{manga}/pages/4"]
      end
    end

    test "goes back to the start of the previous spread", %{conn: conn, manga: manga} do
      {:ok, _settings} = AppSettings.update_settings(%{reader_page_mode: "double"})

      html = read(conn, manga, 5)

      assert href(html, "reader-previous-link") == [~p"/mangas/#{manga}/pages/2"]
    end

    test "ends on the last spread in double mode", %{conn: conn, manga: manga} do
      {:ok, _settings} = AppSettings.update_settings(%{reader_page_mode: "double"})

      html = read(conn, manga, 4)

      assert count(html, "#reader-page-image-4") == 1
      assert count(html, "#reader-page-image-5") == 1
      assert count(html, "#reader-next-disabled") == 1
    end
  end

  describe "manga gallery" do
    test "shows single pages right to left by default", %{conn: conn, manga: manga} do
      html = document(conn, ~p"/mangas/#{manga}")

      assert count(html, "#manga-pages[dir=rtl][data-page-mode=single]") == 1
      assert gallery_spreads(html) == [[1], [2], [3], [4], [5]]
    end

    test "pairs pages as the reader does in double mode", %{conn: conn, manga: manga} do
      {:ok, _settings} = AppSettings.update_settings(%{reader_page_mode: "double"})

      html = document(conn, ~p"/mangas/#{manga}")

      assert count(html, "#manga-pages[data-page-mode=double]") == 1
      assert gallery_spreads(html) == [[:blank, 1], [2, 3], [4, 5]]
    end

    test "follows the reading direction", %{conn: conn, manga: manga} do
      {:ok, _settings} = AppSettings.update_settings(%{reader_direction: "ltr"})

      html = document(conn, ~p"/mangas/#{manga}")

      assert count(html, "#manga-pages[dir=ltr]") == 1
    end
  end
end
