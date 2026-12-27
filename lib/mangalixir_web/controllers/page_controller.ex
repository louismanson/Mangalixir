defmodule MangalixirWeb.PageController do
  @moduledoc """
  The library pages and the admin pages of mangas, original series and the
  catalog. The series pages answer not found while the parodies are turned
  off, and the original series pages while the series are.
  """

  use MangalixirWeb, :controller

  alias Mangalixir.Library
  alias Mangalixir.Library.Epub
  alias Mangalixir.MangaFields
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.MangaImports
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries

  import Phoenix.Component, only: [to_form: 1]

  @manga_gallery_page_size 40
  @reader_preload_count 4

  plug :require_setting, :show_parodies when action in [:series, :series_mangas]
  plug :require_setting, :show_series when action in [:original_series, :original_series_show]

  @doc ~S"""
  The library: the standalone mangas and the original series, newest first,
  narrowed by the search `q`. Searching the value of a field, such as a type
  or a tag, lists the chapters that have it too.

  ## Examples

      GET /?q=naruto&page=2

  """
  def home(conn, params) do
    search_query = manga_search_query(params)

    mangas_page =
      conn
      |> library_opts()
      |> Keyword.merge(
        standalone_only: conn.assigns.show_series,
        include_parodies: conn.assigns.show_parodies
      )
      |> Keyword.merge(page_opts(conn))
      |> then(&Mangas.paginate_search_mangas(search_query, &1))

    render(conn, :home,
      mangas: mangas_page.entries,
      pagination: mangas_page,
      original_series_list: home_original_series(conn, search_query, mangas_page),
      current_original_series: nil,
      view_mode: :default,
      selected_field_kind: nil,
      selected_field_value: nil,
      search_query: search_query
    )
  end

  @doc ~S"""
  The catalog values the search box of every page suggests, as JSON.

  ## Examples

      GET /search-suggestions

  """
  def search_suggestions(conn, _params),
    do: json(conn, manga_field_suggestions(conn.assigns.blacklisted_tags))

  @doc ~S"""
  Every ebook, light novel or not, newest first. The ones of a series are
  listed too.

  ## Examples

      GET /ebooks?page=2

  """
  def ebooks(conn, _params) do
    mangas_page =
      conn
      |> library_opts()
      |> Keyword.merge(format: "ebook", include_parodies: conn.assigns.show_parodies)
      |> Keyword.merge(page_opts(conn))
      |> Mangas.paginate_mangas()

    render(conn, :home,
      mangas: mangas_page.entries,
      pagination: mangas_page,
      original_series_list: [],
      current_original_series: nil,
      view_mode: :ebooks,
      selected_field_kind: "ebook",
      selected_field_value: nil,
      search_query: ""
    )
  end

  @doc ~S"""
  Every tag, as an index.

  ## Examples

      GET /tags

  """
  def tags(conn, _params) do
    render_manga_field_values(conn, "tag")
  end

  @doc ~S"""
  The mangas with a tag.

  ## Examples

      GET /tags/female%3Aglasses

  """
  def tag(conn, %{"tag_name" => tag_name}) do
    render_mangas_by_field(conn, "tag", tag_name)
  end

  @doc ~S"""
  Every artist, as an index.

  ## Examples

      GET /artists

  """
  def artists(conn, _params), do: render_manga_field_values(conn, "artist")

  @doc ~S"""
  The mangas of an artist.

  ## Examples

      GET /artists/oda_eiichiro

  """
  def artist(conn, %{"artist_name" => artist_name}),
    do: render_mangas_by_field(conn, "artist", artist_name)

  @doc ~S"""
  Every circle, as an index.

  ## Examples

      GET /circles

  """
  def circles(conn, _params), do: render_manga_field_values(conn, "circle")

  @doc ~S"""
  The mangas of a circle.

  ## Examples

      GET /circles/team_shanghai

  """
  def circle(conn, %{"circle_name" => circle_name}),
    do: render_mangas_by_field(conn, "circle", circle_name)

  @doc ~S"""
  Every type, as an index.

  ## Examples

      GET /types

  """
  def types(conn, _params), do: render_manga_field_values(conn, "type")

  @doc ~S"""
  The mangas of a type.

  ## Examples

      GET /types/doujinshi

  """
  def type(conn, %{"type_name" => type_name}), do: render_mangas_by_field(conn, "type", type_name)

  @doc ~S"""
  Every language, as an index.

  ## Examples

      GET /languages

  """
  def languages(conn, _params), do: render_manga_field_values(conn, "language")

  @doc ~S"""
  The mangas in a language.

  ## Examples

      GET /languages/english

  """
  def language(conn, %{"language_name" => language_name}),
    do: render_mangas_by_field(conn, "language", language_name)

  @doc ~S"""
  Every character, as an index.

  ## Examples

      GET /characters

  """
  def characters(conn, _params), do: render_manga_field_values(conn, "character")

  @doc ~S"""
  The mangas with a character.

  ## Examples

      GET /characters/naruto_uzumaki

  """
  def character(conn, %{"character_name" => character_name}),
    do: render_mangas_by_field(conn, "character", character_name)

  @doc ~S"""
  Every series name parodies use, with how many use it. Not found while
  the parodies are turned off.

  ## Examples

      GET /series

  """
  def series(conn, _params) do
    fields =
      conn
      |> library_opts()
      |> Mangas.list_series_names_with_counts()
      |> Enum.map(&Map.take(&1, [:name, :manga_count]))

    render(conn, :manga_field_values, field_kind: "series", fields: fields)
  end

  @doc ~S"""
  The parodies of a series. A series with an original series of the same
  name sends to its parodies there.

  ## Examples

      GET /series/naruto

  """
  def series_mangas(conn, %{"series_name" => series_name}) do
    conn.assigns.show_series
    |> original_series_named(series_name)
    |> render_series_mangas(conn, series_name)
  end

  defp original_series_named(true = _show_series?, name),
    do: Mangas.get_original_series_by_name(name)

  defp original_series_named(false = _show_series?, _name), do: nil

  defp render_series_mangas(%OriginalSeries{name: name}, conn, _series_name),
    do: redirect(conn, to: ~p"/original-series/#{name}?view=parodies")

  defp render_series_mangas(nil, conn, series_name),
    do: render_mangas_by_field(conn, "series", series_name)

  @doc ~S"""
  Every original series, with its chapter count. Not found while the
  original series are turned off.

  ## Examples

      GET /original-series

  """
  def original_series(conn, _params) do
    fields =
      conn
      |> library_opts()
      |> Mangas.list_original_series_with_counts()
      |> Enum.map(
        &%{name: &1.name, manga_count: &1.chapter_count + &1.novel_count, cover: &1.cover}
      )

    render(conn, :manga_field_values, field_kind: "original_series", fields: fields)
  end

  @doc ~S"""
  The chapters of an original series, its novels with `view=novels`, or its
  parodies with `view=parodies`. A series that only has novels starts there.

  ## Examples

      GET /original-series/naruto
      GET /original-series/naruto?view=novels
      GET /original-series/naruto?view=parodies

  """
  def original_series_show(conn, %{"original_series_name" => name} = params) do
    original_series = Mangas.get_original_series_by_name!(name, library_opts(conn))

    view_mode =
      original_series_view_mode(params["view"], conn.assigns.show_parodies, original_series)

    mangas_page =
      original_series_page(original_series, view_mode, library_opts(conn) ++ page_opts(conn))

    render(conn, :home,
      mangas: mangas_page.entries,
      pagination: mangas_page,
      original_series_list: [],
      current_original_series: original_series,
      view_mode: view_mode,
      selected_field_kind: "original_series",
      selected_field_value: name,
      search_query: ""
    )
  end

  defp original_series_view_mode("parodies", true = _show_parodies?, _series), do: :parodies
  defp original_series_view_mode("novels", _show_parodies?, _series), do: :novels

  defp original_series_view_mode(view, _show_parodies?, %{chapter_count: 0, novel_count: count})
       when view != "chapters" and count > 0,
       do: :novels

  defp original_series_view_mode(_view, _show_parodies?, _series), do: :original_chapters

  defp original_series_page(original_series, :original_chapters, opts),
    do:
      Mangas.paginate_chapters_for_original_series(original_series, [{:format, "images"} | opts])

  defp original_series_page(original_series, :novels, opts),
    do: Mangas.paginate_chapters_for_original_series(original_series, [{:format, "ebook"} | opts])

  defp original_series_page(original_series, :parodies, opts),
    do: Mangas.paginate_parodies_for_original_series(original_series, opts)

  @doc ~S"""
  The details of a manga and one section of its page gallery, or the table of
  contents of an ebook.

  ## Examples

      GET /mangas/12?page=2

  """
  def show_manga(conn, %{"id" => id} = params) do
    manga = Mangas.get_manga!(id, library_opts(conn))
    files = gallery_source(manga)
    gallery_page_number = gallery_page_number(params["page"], files)
    gallery_page_count = gallery_page_count(files)
    {prev_chapter, next_chapter} = Mangas.get_adjacent_chapters(manga, library_opts(conn))

    render(conn, :show_manga,
      manga: manga,
      contents: ebook_contents(manga),
      prev_chapter: prev_chapter,
      next_chapter: next_chapter,
      original_series: manga_original_series(conn, manga),
      manga_gallery_page_size: @manga_gallery_page_size,
      manga_gallery_page_number: gallery_page_number,
      manga_gallery_page_count: gallery_page_count,
      manga_gallery_previous_page: previous_page(gallery_page_number),
      manga_gallery_next_page: next_gallery_page(gallery_page_number, gallery_page_count),
      manga_gallery_files: gallery_files(files, gallery_page_number)
    )
  end

  defp gallery_source(%Manga{format: "ebook"}), do: []
  defp gallery_source(%Manga{files: files}), do: files

  defp ebook_contents(%Manga{format: "ebook"} = manga) do
    case open_ebook(manga) do
      {:ok, epub} -> contents(epub)
      {:error, _reason} -> []
    end
  end

  defp ebook_contents(_manga), do: []

  defp open_ebook(manga) do
    manga
    |> Manga.source_path()
    |> Library.open_epub()
  end

  defp contents(epub) do
    epub
    |> Epub.toc()
    |> contents_or_sections(epub)
  end

  defp contents_or_sections([], %Epub{sections: sections}) do
    Enum.map(1..length(sections), &%{title: nil, section: &1, anchor: nil, depth: 0})
  end

  defp contents_or_sections(toc, _epub), do: toc

  @doc ~S"""
  The reader at a page, or at the spread that holds it, or at a section of an
  ebook. A page out of range sends back to the manga. The next pages are
  preloaded.

  ## Examples

      GET /mangas/12/pages/3

  """
  def show_manga_page(conn, %{"id" => id, "page" => page}) do
    manga = Mangas.get_manga!(id, library_opts(conn))

    manga
    |> Manga.ebook?()
    |> render_reader(conn, manga, Integer.parse(page))
  end

  defp render_reader(true = _ebook?, conn, manga, {number, ""}) when number > 0 do
    with {:ok, epub} <- open_ebook(manga),
         {:ok, html} <- Epub.section(epub, number, section_urls(manga)) do
      render_section(conn, manga, epub, number, html)
    else
      {:error, _reason} -> page_not_available(conn, manga)
    end
  end

  defp render_reader(false = _ebook?, conn, %Manga{files: files} = manga, {number, ""})
       when number > 0 and number <= length(files),
       do: render_page(conn, manga, number)

  defp render_reader(_ebook?, conn, manga, _invalid_page), do: page_not_available(conn, manga)

  defp page_not_available(conn, manga) do
    conn
    |> put_flash(:error, gettext("That page is not available."))
    |> redirect(to: ~p"/mangas/#{manga}")
  end

  defp section_urls(manga) do
    source_path = Manga.source_path(manga)

    [
      image_url: &(source_path |> Library.page_urls([&1]) |> hd()),
      section_url: &section_url(manga, &1, &2)
    ]
  end

  defp section_url(manga, number, nil = _anchor), do: ~p"/mangas/#{manga}/pages/#{number}"

  defp section_url(manga, number, anchor),
    do: section_url(manga, number, nil) <> "#" <> URI.encode(Epub.Html.book_id(anchor))

  defp render_section(conn, manga, epub, number, html) do
    {_prev_chapter, next_chapter} = Mangas.get_adjacent_chapters(manga, library_opts(conn))
    page_count = length(epub.sections)
    contents = contents(epub)

    render(conn, :show_manga_section,
      manga: manga,
      section_html: html,
      language: section_language(Epub.metadata(epub)),
      section_title: Epub.section_title(contents, number),
      contents: contents,
      page_number: number,
      page_count: page_count,
      previous_page: previous_page(number),
      next_page: next_page(number, page_count),
      next_chapter: next_chapter
    )
  end

  defp section_language(%{language: ""}), do: nil
  defp section_language(%{language: language}), do: language

  defp render_page(conn, manga, page_number) do
    page_count = length(manga.files)
    page_mode = conn.assigns.reader_page_mode
    page_numbers = spread_pages(page_number, page_count, page_mode)
    {prev_chapter, next_chapter} = Mangas.get_adjacent_chapters(manga, library_opts(conn))

    render(conn, :show_manga_page,
      manga: manga,
      page_number: page_number,
      page_numbers: page_numbers,
      page_count: page_count,
      prev_chapter: prev_chapter,
      next_chapter: next_chapter,
      previous_page: previous_spread_page(page_numbers, page_count, page_mode),
      next_page: page_numbers |> List.last() |> next_page(page_count),
      preload_files: Enum.slice(manga.files, List.last(page_numbers), @reader_preload_count)
    )
  end

  @doc ~S"""
  The admin dashboard: every manga and the library totals.

  ## Examples

      GET /admin

  """
  def admin(conn, _params) do
    mangas_page = conn |> page_opts() |> Mangas.paginate_mangas()

    render(conn, :admin,
      mangas: mangas_page.entries,
      pagination: mangas_page,
      manga_count: mangas_page.total,
      page_count: Mangas.count_manga_pages(),
      tag_count: Mangas.count_manga_tags(),
      series_count: Mangas.count_original_series()
    )
  end

  @doc ~S"""
  The form to upload a manga.

  ## Examples

      GET /admin/mangas/new

  """
  def new_manga(conn, _params) do
    render_new_manga(conn, Mangas.change_manga(%Manga{}), :ok)
  end

  defp render_new_manga(conn, changeset, status) do
    render_manga_form(conn, changeset,
      status: status,
      page_title: gettext("New manga"),
      page_description: gettext("Fill in the metadata and choose a folder of pages or an EPUB."),
      form_action: ~p"/admin/mangas",
      form_method: "post",
      submit_label: gettext("Load manga")
    )
  end

  @doc ~S"""
  The form to import many manga folders at once.

  ## Examples

      GET /admin/mangas/import

  """
  def import_mangas_new(conn, _params) do
    render_import_mangas(conn)
  end

  @doc ~S"""
  The catalog admin: one page of a kind of values, with a search.

  ## Examples

      GET /admin/manga-fields?kind=tag&q=glasses&page=2

  """
  def manga_fields(conn, params) do
    render_manga_fields(conn, MangaFields.change_manga_field(%MangaField{}), params)
  end

  @doc ~S"""
  Adds a value to the catalog.

  ## Examples

      POST /admin/manga-fields

  """
  def create_manga_field(conn, %{"manga_field" => manga_field_params}) do
    case MangaFields.create_manga_field(normalize_manga_field_params(manga_field_params)) do
      {:ok, manga_field} ->
        conn
        |> put_flash(:info, gettext("Field created successfully."))
        |> redirect(to: ~p"/admin/manga-fields?#{[kind: manga_field.kind]}")

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the field details."))
        |> render_manga_fields(changeset, manga_field_params, :unprocessable_entity)
    end
  end

  @doc ~S"""
  Deletes a value of the catalog and goes back to the page it was on.

  ## Examples

      DELETE /admin/manga-fields/7

  """
  def delete_manga_field(conn, %{"id" => id} = params) do
    manga_field = MangaFields.get_manga_field!(id)
    {:ok, _manga_field} = MangaFields.delete_manga_field(manga_field)

    return_query =
      [kind: manga_field.kind, q: params["q"], page: params["page"]]
      |> Enum.reject(fn {_key, value} -> value in [nil, ""] end)

    conn
    |> put_flash(:info, gettext("Field deleted successfully."))
    |> redirect(to: ~p"/admin/manga-fields?#{return_query}")
  end

  @doc ~S"""
  Creates a manga from the form and its uploaded pages, or from the uploaded
  EPUB, which wins over the pages.

  ## Examples

      POST /admin/mangas

  """
  def create_manga(conn, %{"manga" => manga_params}) do
    with :ok <- MangaImports.check_ebook(manga_params["ebook_file"]),
         {:ok, _manga} <- create_uploaded_manga(manga_params) do
      conn
      |> put_flash(:info, gettext("Manga loaded successfully."))
      |> redirect(to: ~p"/admin")
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the manga details."))
        |> render_new_manga(changeset, :unprocessable_entity)

      {:error, reason} ->
        conn
        |> put_flash(:error, ebook_error(reason))
        |> render_new_manga(typed_manga(%Manga{}, manga_params), :unprocessable_entity)
    end
  end

  defp create_uploaded_manga(%{"ebook_file" => %Plug.Upload{}} = manga_params),
    do: MangaImports.create_with_ebook(manga_params)

  defp create_uploaded_manga(manga_params) do
    manga_params = MangaImports.apply_metadata(manga_params)

    with {:ok, manga} <- Mangas.create_manga(MangaImports.normalize_params(manga_params)) do
      MangaImports.persist_page_uploads(manga, manga_params["page_files"])
    end
  end

  defp typed_manga(%Manga{files: files} = manga, manga_params),
    do: Mangas.change_manga(manga, MangaImports.normalize_params(manga_params, files))

  defp ebook_error(:drm),
    do: gettext("That EPUB is protected with DRM, so it can't be read here.")

  defp ebook_error(:no_sections), do: gettext("That EPUB has no text to read.")
  defp ebook_error(:not_epub), do: gettext("That file is not a readable EPUB.")

  @doc ~S"""
  Imports every uploaded folder and EPUB as a manga, or as a chapter of the
  chosen original series.

  ## Examples

      POST /admin/mangas/import

  """
  def import_mangas(conn, %{"manga_import" => %{"page_files" => page_uploads} = import_params}) do
    case MangaImports.import_many_page_uploads(page_uploads, import_params["original_series_id"]) do
      %{imported_count: 0} ->
        conn
        |> put_flash(
          :error,
          gettext("Select a folder that contains manga folders or EPUB files.")
        )
        |> put_status(:unprocessable_entity)
        |> render_import_mangas()

      %{imported_count: imported_count, skipped_count: 0} ->
        conn
        |> put_flash(
          :info,
          ngettext(
            "1 manga imported successfully.",
            "%{count} mangas imported successfully.",
            imported_count,
            count: imported_count
          )
        )
        |> redirect(to: ~p"/admin")

      %{imported_count: imported_count, skipped_count: skipped_count} ->
        conn
        |> put_flash(
          :info,
          ngettext(
            "1 manga imported successfully. %{skipped_count} skipped.",
            "%{count} mangas imported successfully. %{skipped_count} skipped.",
            imported_count,
            count: imported_count,
            skipped_count: skipped_count
          )
        )
        |> redirect(to: ~p"/admin")
    end
  end

  def import_mangas(conn, _params) do
    conn
    |> put_flash(:error, gettext("Select a folder that contains manga folders or EPUB files."))
    |> put_status(:unprocessable_entity)
    |> render_import_mangas()
  end

  @doc ~S"""
  The original series admin.

  ## Examples

      GET /admin/original-series

  """
  def admin_original_series(conn, _params) do
    render(conn, :admin_original_series,
      original_series_list: Mangas.list_original_series_with_counts()
    )
  end

  @doc ~S"""
  The form to create an original series.

  ## Examples

      GET /admin/original-series/new

  """
  def new_original_series(conn, _params) do
    render_new_original_series(conn, Mangas.change_original_series(%OriginalSeries{}))
  end

  @doc ~S"""
  Creates an original series.

  ## Examples

      POST /admin/original-series

  """
  def create_original_series(conn, %{"original_series" => original_series_params}) do
    case Mangas.create_original_series(original_series_params) do
      {:ok, _original_series} ->
        conn
        |> put_flash(:info, gettext("Original series created successfully."))
        |> redirect(to: ~p"/admin/original-series")

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the original series details."))
        |> render_new_original_series(changeset, :unprocessable_entity)
    end
  end

  @doc ~S"""
  The form to edit an original series.

  ## Examples

      GET /admin/original-series/3/edit

  """
  def edit_original_series(conn, %{"id" => id}) do
    original_series = Mangas.get_original_series!(id)

    render(conn, :edit_original_series,
      original_series: original_series,
      form: to_form(Mangas.change_original_series(original_series)),
      languages: MangaFields.list_manga_fields("language"),
      series_names: series_names()
    )
  end

  @doc ~S"""
  Updates an original series and its chapters, see
  `Mangalixir.Mangas.update_original_series/2`.

  ## Examples

      PUT /admin/original-series/3

  """
  def update_original_series(conn, %{"id" => id, "original_series" => original_series_params}) do
    original_series = Mangas.get_original_series!(id)

    case Mangas.update_original_series(original_series, original_series_params) do
      {:ok, _original_series} ->
        conn
        |> put_flash(:info, gettext("Original series updated successfully."))
        |> redirect(to: ~p"/admin/original-series")

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the original series details."))
        |> put_status(:unprocessable_entity)
        |> render(:edit_original_series,
          original_series: original_series,
          form: to_form(changeset),
          languages: MangaFields.list_manga_fields("language"),
          series_names: series_names()
        )
    end
  end

  @doc ~S"""
  Deletes an original series and keeps its chapters as standalone mangas.

  ## Examples

      DELETE /admin/original-series/3

  """
  def delete_original_series(conn, %{"id" => id}) do
    {:ok, _original_series} =
      id
      |> Mangas.get_original_series!()
      |> Mangas.delete_original_series()

    conn
    |> put_flash(
      :info,
      gettext("Original series deleted. Its chapters stay as standalone mangas.")
    )
    |> redirect(to: ~p"/admin/original-series")
  end

  defp render_new_original_series(conn, changeset, status \\ :ok) do
    conn
    |> put_status(status)
    |> render(:new_original_series,
      form: to_form(changeset),
      statuses: OriginalSeries.statuses(),
      languages: MangaFields.list_manga_fields("language"),
      series_names: series_names()
    )
  end

  defp series_names, do: Enum.map(Mangas.list_series_names_with_counts(), & &1.name)

  defp render_import_mangas(conn) do
    render(conn, :import_mangas, original_series: Mangas.list_original_series())
  end

  @doc ~S"""
  The form to edit a manga.

  ## Examples

      GET /admin/mangas/12/edit

  """
  def edit_manga(conn, %{"id" => id}) do
    manga = Mangas.get_manga!(id)

    render_edit_manga(conn, manga, Mangas.change_manga(manga), :ok)
  end

  defp render_edit_manga(conn, manga, changeset, status) do
    render_manga_form(conn, changeset,
      status: status,
      manga: manga,
      page_title: gettext("Edit manga"),
      page_description: gettext("Update the metadata or replace the pages."),
      form_action: ~p"/admin/mangas/#{manga}",
      form_method: "put",
      submit_label: gettext("Save changes")
    )
  end

  @doc ~S"""
  Updates a manga and replaces its pages with the uploaded ones, or with the
  uploaded EPUB. The pages of a scanned manga stay in the library, so an
  upload can't replace them.

  ## Examples

      PUT /admin/mangas/12

  """
  def update_manga(conn, %{"id" => id, "manga" => manga_params}) do
    manga = Mangas.get_manga!(id)
    uploads = editable_uploads(manga, manga_params)

    with :ok <- MangaImports.check_ebook(uploads["ebook_file"]),
         {:ok, manga} <-
           Mangas.update_manga(manga, MangaImports.normalize_params(manga_params, manga.files)),
         {:ok, _manga} <- replace_pages(manga, uploads) do
      conn
      |> put_flash(:info, gettext("Manga updated successfully."))
      |> redirect(to: ~p"/admin")
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the manga details."))
        |> render_edit_manga(manga, changeset, :unprocessable_entity)

      {:error, reason} ->
        conn
        |> put_flash(:error, ebook_error(reason))
        |> render_edit_manga(manga, typed_manga(manga, manga_params), :unprocessable_entity)
    end
  end

  defp replace_pages(manga, %{"ebook_file" => %Plug.Upload{} = upload}),
    do: MangaImports.persist_ebook_upload(manga, upload)

  defp replace_pages(manga, uploads),
    do: MangaImports.persist_page_uploads(manga, uploads["page_files"])

  defp editable_uploads(manga, manga_params) do
    manga
    |> Manga.scanned?()
    |> uploads_for(Map.take(manga_params, ["page_files", "ebook_file"]))
  end

  defp uploads_for(true = _scanned?, _uploads), do: %{}
  defp uploads_for(false = _scanned?, uploads), do: uploads

  @doc ~S"""
  Deletes a manga and the folder of its pages.

  ## Examples

      DELETE /admin/mangas/12

  """
  def delete_manga(conn, %{"id" => id}) do
    manga = Mangas.get_manga!(id)
    {:ok, _manga} = Mangas.delete_manga(manga)

    conn
    |> put_flash(:info, gettext("Manga deleted successfully."))
    |> redirect(to: ~p"/admin")
  end

  defp render_manga_form(conn, changeset, opts) do
    status = Keyword.get(opts, :status, :ok)

    conn
    |> put_status(status)
    |> render(:new_manga,
      form: to_form(changeset),
      manga_fields: MangaFields.grouped_manga_fields(),
      original_series: Mangas.list_original_series(),
      series_names: series_names(),
      manga: Keyword.get(opts, :manga),
      page_title: Keyword.fetch!(opts, :page_title),
      page_description: Keyword.fetch!(opts, :page_description),
      form_action: Keyword.fetch!(opts, :form_action),
      form_method: Keyword.fetch!(opts, :form_method),
      submit_label: Keyword.fetch!(opts, :submit_label)
    )
  end

  defp require_setting(conn, setting), do: conn |> setting_on?(setting) |> require_on(conn)

  defp setting_on?(conn, setting), do: Map.fetch!(conn.assigns, setting)

  defp require_on(true = _on?, conn), do: conn

  defp require_on(false = _on?, conn) do
    conn
    |> put_root_layout(false)
    |> put_status(:not_found)
    |> put_view(html: MangalixirWeb.ErrorHTML)
    |> render(:"404")
    |> halt()
  end

  defp manga_search_query(%{"q" => query}) when is_binary(query) do
    query
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
  end

  defp manga_search_query(_params), do: ""

  defp manga_field_suggestions(blacklisted_tags) do
    MangaFields.list_manga_fields()
    |> Enum.reject(&blacklisted_tag?(&1, blacklisted_tags))
    |> Enum.map(fn manga_field ->
      %{
        value: manga_field.name,
        label: manga_field_suggestion_label(manga_field),
        kind: manga_field_kind_label(manga_field.kind)
      }
    end)
  end

  defp blacklisted_tag?(%{kind: "tag", name: name}, blacklisted_tags),
    do: name in blacklisted_tags

  defp blacklisted_tag?(_manga_field, _blacklisted_tags), do: false

  defp manga_field_suggestion_label(%{kind: "tag", name: "female:" <> name}) do
    gettext("Female: %{name}", name: manga_field_name_label(name))
  end

  defp manga_field_suggestion_label(%{kind: "tag", name: "male:" <> name}) do
    gettext("Male: %{name}", name: manga_field_name_label(name))
  end

  defp manga_field_suggestion_label(%{name: name}), do: manga_field_name_label(name)

  defp manga_field_name_label(name) do
    name
    |> String.replace("_", " ")
    |> String.split(~r/\s+/, trim: true)
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp manga_field_kind_label("artist"), do: gettext("Artist")
  defp manga_field_kind_label("tag"), do: gettext("Tag")
  defp manga_field_kind_label("circle"), do: gettext("Circle")
  defp manga_field_kind_label("type"), do: gettext("Type")
  defp manga_field_kind_label("language"), do: gettext("Language")
  defp manga_field_kind_label("character"), do: gettext("Character")
  defp manga_field_kind_label(kind), do: kind

  defp render_manga_fields(conn, changeset, params, status \\ :ok) do
    kind = manga_fields_kind(params["kind"])
    search = params |> Map.get("q", "") |> to_string() |> String.trim()

    conn
    |> put_status(status)
    |> render(:manga_fields,
      form: to_form(changeset),
      kinds: MangaFields.kinds(),
      kind: kind,
      search: search,
      counts: MangaFields.count_manga_fields_by_kind(),
      fields_page:
        MangaFields.paginate_manga_fields(kind, search: search, page: page_param(params["page"]))
    )
  end

  defp manga_fields_kind(kind) do
    kinds = MangaFields.kinds()
    Enum.find(kinds, List.first(kinds), &(&1 == kind))
  end

  defp page_param(page) when is_binary(page) do
    case Integer.parse(page) do
      {number, ""} -> number
      _invalid_page -> 1
    end
  end

  defp page_param(_page), do: 1

  defp render_manga_field_values(conn, kind) do
    usage_counts =
      conn
      |> library_opts()
      |> Keyword.put(:include_parodies, conn.assigns.show_parodies)
      |> Mangas.list_mangas()
      |> Enum.flat_map(&manga_field_values(&1, kind))
      |> Enum.frequencies()

    fields =
      kind
      |> MangaFields.list_manga_fields()
      |> Enum.reject(&blacklisted_tag?(&1, conn.assigns.blacklisted_tags))
      |> Enum.map(fn field ->
        %{name: field.name, manga_count: Map.get(usage_counts, field.name, 0)}
      end)

    render(conn, :manga_field_values, field_kind: kind, fields: fields)
  end

  defp render_mangas_by_field(conn, kind, value) do
    mangas_page =
      conn
      |> library_opts()
      |> Keyword.put(:include_parodies, conn.assigns.show_parodies)
      |> Keyword.merge(page_opts(conn))
      |> then(&Mangas.paginate_mangas_by_field(kind, value, &1))

    render(conn, :home,
      mangas: mangas_page.entries,
      pagination: mangas_page,
      original_series_list: [],
      current_original_series: nil,
      view_mode: :default,
      selected_field_kind: kind,
      selected_field_value: value,
      search_query: ""
    )
  end

  defp library_opts(conn), do: [exclude_tags: conn.assigns.blacklisted_tags]

  defp page_opts(conn),
    do: [page: page_param(conn.params["page"]), per_page: conn.assigns.mangas_per_page]

  defp home_original_series(%{assigns: %{show_series: true}} = conn, search_query, %{page: 1}),
    do: Mangas.search_original_series(search_query, library_opts(conn))

  defp home_original_series(_conn, _search_query, _mangas_page), do: []

  defp manga_original_series(%{assigns: %{show_series: true}}, manga),
    do: Mangas.get_original_series_for_manga(manga)

  defp manga_original_series(_conn, _manga), do: []

  defp manga_field_values(manga, "artist"), do: manga.artists
  defp manga_field_values(manga, "tag"), do: manga.tags
  defp manga_field_values(manga, "circle"), do: present_text_value(manga.circle)
  defp manga_field_values(manga, "type"), do: present_text_value(manga.type)
  defp manga_field_values(manga, "language"), do: present_text_value(manga.language)
  defp manga_field_values(manga, "character"), do: manga.characters

  defp present_text_value(value) when value in [nil, ""], do: []
  defp present_text_value(value), do: [value]

  defp previous_page(1), do: nil
  defp previous_page(page_number), do: page_number - 1

  defp next_page(page_number, page_count) when page_number == page_count, do: nil
  defp next_page(page_number, _page_count), do: page_number + 1

  defp spread_pages(page_number, page_count, "double") when page_number > 1 do
    first = page_number - rem(page_number, 2)

    Enum.to_list(first..min(first + 1, page_count))
  end

  defp spread_pages(page_number, _page_count, _page_mode), do: [page_number]

  defp previous_spread_page([1 | _pages], _page_count, _page_mode), do: nil

  defp previous_spread_page([first | _pages], page_count, page_mode) do
    (first - 1)
    |> spread_pages(page_count, page_mode)
    |> hd()
  end

  defp normalize_manga_field_params(%{"kind" => "tag", "gender" => gender} = params)
       when gender in ["female", "male"] do
    params
    |> Map.put("name", params["name"] |> tag_base_name() |> gendered_tag_name(gender))
    |> Map.delete("gender")
  end

  defp normalize_manga_field_params(params), do: Map.delete(params, "gender")

  defp tag_base_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.split(":", parts: 2)
    |> List.last()
    |> String.trim()
  end

  defp tag_base_name(_name), do: ""

  defp gendered_tag_name("", _gender), do: ""
  defp gendered_tag_name(name, gender), do: "#{gender}:#{name}"

  defp gallery_page_number(page, files) do
    page_count = gallery_page_count(files)

    case Integer.parse(to_string(page || "1")) do
      {page_number, ""} when page_number >= 1 ->
        min(page_number, page_count)

      _invalid_page ->
        1
    end
  end

  defp gallery_page_count([]), do: 1

  defp gallery_page_count(files) do
    page_count = length(files)

    div(page_count + @manga_gallery_page_size - 1, @manga_gallery_page_size)
  end

  defp gallery_files(files, page_number) do
    offset = (page_number - 1) * @manga_gallery_page_size

    files
    |> Enum.with_index(1)
    |> Enum.slice(offset, @manga_gallery_page_size)
  end

  defp next_gallery_page(page_number, page_count) when page_number < page_count do
    page_number + 1
  end

  defp next_gallery_page(_page_number, _page_count), do: nil
end
