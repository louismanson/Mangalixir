defmodule Mangalixir.Library.Epub do
  @moduledoc """
  Reads an EPUB: a zip with a package document (OPF) that lists the documents
  of the book in reading order, the spine.

  An EPUB of text is an `"ebook"` and each document of its spine is a section
  the reader shows. An EPUB with a fixed layout is a manga packed as an EPUB:
  each document only holds the image of a page, so its layout is `"images"`
  and its pages are those images.

  A book whose documents are encrypted can't be read. The fonts many books
  scramble don't count, since the app never uses them.
  """

  alias Mangalixir.Library.Epub.Html
  alias Mangalixir.Library.Epub.Xml
  alias Mangalixir.Library.Zip
  alias Mangalixir.MangaImports.Metadata

  @container "META-INF/container.xml"
  @encryption "META-INF/encryption.xml"
  @document_types ~w(application/xhtml+xml text/html)
  @document_extensions ~w(.xhtml .html .htm)
  @max_document_bytes 16_000_000
  @cover_sections 3

  defstruct [:path, :package, :package_entry, :layout, sizes: %{}, sections: [], images: []]

  @type t :: %__MODULE__{}

  @doc """
  Opens the EPUB at the absolute `path`, whatever its file name. The error is
  `:drm` for a protected book, `:not_epub` for any other file, or
  `:no_sections` for a book without documents.

  ## Examples

      iex> open("/library/Novel.epub")
      {:ok, %Epub{layout: "ebook", sections: ["OEBPS/cover.xhtml", "OEBPS/chapter1.xhtml"]}}

      iex> open("/library/notes.txt")
      {:error, :not_epub}

  """
  def open(path) do
    with {:ok, sizes} <- zip_sizes(path),
         epub = %__MODULE__{path: path, sizes: sizes},
         {:ok, package_entry} <- package_entry(epub),
         {:ok, package} <- xml(epub, package_entry) do
      %{epub | package: package, package_entry: package_entry}
      |> put_sections()
      |> check_sections()
    end
  end

  defp zip_sizes(path) do
    case Zip.entries(path) do
      {:ok, sizes} -> {:ok, sizes}
      {:error, _message} -> {:error, :not_epub}
    end
  end

  defp package_entry(epub) do
    with {:ok, container} <- xml(epub, @container),
         %Xml{attrs: %{"full-path" => entry}} <- Xml.first(container, "rootfile") do
      {:ok, entry}
    else
      _missing -> {:error, :not_epub}
    end
  end

  defp xml(epub, entry) do
    with {:ok, binary} <- document(epub, entry),
         {:ok, xml} <- Xml.parse(binary) do
      {:ok, xml}
    else
      _unreadable -> {:error, :not_epub}
    end
  end

  defp document(%__MODULE__{sizes: sizes, path: path}, entry) do
    case Map.get(sizes, entry) do
      size when size in 0..@max_document_bytes -> Zip.read(path, entry)
      _missing_or_huge -> {:error, :not_found}
    end
  end

  defp documents(%__MODULE__{sizes: sizes, path: path}, entries) do
    entries
    |> Enum.filter(&(Map.get(sizes, &1) in 0..@max_document_bytes))
    |> then(&Zip.read_many(path, &1))
    |> read_documents()
  end

  defp read_documents({:ok, documents}), do: documents
  defp read_documents({:error, _reason}), do: %{}

  defp put_sections(epub) do
    items = Map.new(manifest(epub), &{&1.id, &1})

    epub.package
    |> Xml.all("itemref")
    |> Enum.reject(&(&1.attrs["linear"] == "no"))
    |> Enum.map(&Map.get(items, &1.attrs["idref"]))
    |> Enum.filter(&section?(&1, epub.sizes))
    |> Enum.map(& &1.entry)
    |> Enum.uniq()
    |> then(&%{epub | sections: &1})
  end

  defp section?(nil, _sizes), do: false

  defp section?(%{entry: entry, type: type}, sizes) do
    Map.has_key?(sizes, entry) and
      (type in @document_types or
         String.downcase(Path.extname(entry)) in @document_extensions)
  end

  defp manifest(%__MODULE__{package: package, package_entry: package_entry}) do
    package
    |> Xml.all("item")
    |> Enum.map(fn %Xml{attrs: attrs} ->
      %{
        id: attrs["id"],
        type: attrs["media-type"],
        properties: String.split(attrs["properties"] || ""),
        entry: resolved_entry(package_entry, attrs["href"])
      }
    end)
  end

  defp resolved_entry(_base, nil), do: nil

  defp resolved_entry(base, href) do
    case resolve(base, href) do
      {entry, _fragment} -> entry
      nil -> nil
    end
  end

  defp check_sections(%__MODULE__{sections: []}), do: {:error, :no_sections}

  defp check_sections(epub) do
    epub
    |> encrypted_entries()
    |> Enum.any?(&(&1 in epub.sections))
    |> readable(epub)
  end

  defp readable(true = _encrypted?, _epub), do: {:error, :drm}

  defp readable(false = _encrypted?, epub) do
    epub
    |> fixed_layout?()
    |> page_images(epub)
    |> then(&{:ok, put_layout(epub, &1)})
  end

  defp encrypted_entries(epub) do
    case xml(epub, @encryption) do
      {:ok, encryption} ->
        encryption
        |> Xml.all("CipherReference")
        |> Enum.map(&resolved_entry("", &1.attrs["URI"]))

      {:error, _reason} ->
        []
    end
  end

  defp fixed_layout?(%__MODULE__{package: package}) do
    package
    |> Xml.all("meta")
    |> Enum.any?(&fixed_layout_meta?/1)
  end

  defp fixed_layout_meta?(%Xml{attrs: %{"property" => "rendition:layout"}} = meta),
    do: Xml.text(meta) == "pre-paginated"

  defp fixed_layout_meta?(%Xml{attrs: %{"name" => "fixed-layout", "content" => content}}),
    do: String.downcase(content) == "true"

  defp fixed_layout_meta?(_meta), do: false

  defp page_images(true = _fixed?, epub), do: section_images(epub, epub.sections)
  defp page_images(false = _fixed?, _epub), do: []

  defp put_layout(epub, []), do: %{epub | layout: "ebook"}
  defp put_layout(epub, images), do: %{epub | layout: "images", images: images}

  defp section_images(epub, sections) do
    documents = documents(epub, sections)

    sections
    |> Enum.flat_map(&document_images(epub, &1, Map.get(documents, &1)))
    |> Enum.uniq()
  end

  defp document_images(_epub, _section, nil), do: []

  defp document_images(epub, section, document) do
    document
    |> Html.parse()
    |> Html.images()
    |> Enum.map(&image_entry(epub, section, &1))
    |> Enum.reject(&is_nil/1)
  end

  defp image_entry(epub, section, source) do
    section
    |> resolved_entry(source)
    |> existing_image(epub)
  end

  defp existing_image(entry, %__MODULE__{sizes: sizes}) when is_map_key(sizes, entry) do
    case Metadata.image_file?(entry) do
      true -> entry
      false -> nil
    end
  end

  defp existing_image(_entry, _epub), do: nil

  @doc """
  Why an EPUB can't be read, for the library scan.

  ## Examples

      iex> error_message(:drm)
      "the book is protected with DRM"

  """
  def error_message(:drm), do: "the book is protected with DRM"
  def error_message(:no_sections), do: "the EPUB has no documents to read"
  def error_message(:not_epub), do: "not a readable EPUB"

  @doc """
  The names of the pages of the book: its documents, or its images when the
  layout is fixed.

  ## Examples

      iex> pages(epub)
      ["OEBPS/cover.xhtml", "OEBPS/chapter1.xhtml"]

  """
  def pages(%__MODULE__{layout: "images", images: images}), do: images
  def pages(%__MODULE__{sections: sections}), do: sections

  @doc """
  The name of the cover image: the one the package names, else the first
  image of the first documents. Nil without any.

  ## Examples

      iex> cover(epub)
      "OEBPS/Images/cover.jpg"

  """
  def cover(%__MODULE__{} = epub) do
    epub
    |> named_cover()
    |> existing_image(epub)
    |> cover_or_first_image(epub)
  end

  defp cover_or_first_image(nil, epub) do
    epub
    |> section_images(Enum.take(epub.sections, @cover_sections))
    |> List.first()
  end

  defp cover_or_first_image(entry, _epub), do: entry

  defp named_cover(epub) do
    items = manifest(epub)
    cover_id = cover_id(epub)

    items
    |> Enum.find(Enum.find(items, &(&1.id == cover_id)), &("cover-image" in &1.properties))
    |> cover_entry()
  end

  defp cover_entry(nil), do: nil
  defp cover_entry(%{entry: entry}), do: entry

  defp cover_id(%__MODULE__{package: package}) do
    package
    |> Xml.all("meta")
    |> named_meta("cover") || :no_cover
  end

  @doc """
  The table of contents, from the navigation document of EPUB 3 or the NCX of
  EPUB 2: the title of each entry, the number of its section, the id inside
  it, if any, and its depth. Empty when the book has none.

  ## Examples

      iex> toc(epub)
      [%{title: "Chapter 1", section: 2, anchor: nil, depth: 0}]

  """
  def toc(%__MODULE__{} = epub) do
    numbers = section_numbers(epub)

    epub
    |> nav_entries()
    |> entries_or_ncx(epub)
    |> Enum.flat_map(&toc_entry(&1, numbers))
  end

  defp section_numbers(%__MODULE__{sections: sections}) do
    sections
    |> Enum.with_index(1)
    |> Map.new()
  end

  defp toc_entry(%{title: title, target: {entry, anchor}, depth: depth}, numbers)
       when is_map_key(numbers, entry),
       do: [%{title: title, section: Map.fetch!(numbers, entry), anchor: anchor, depth: depth}]

  defp toc_entry(_outside_the_spine, _numbers), do: []

  defp nav_entries(epub) do
    epub
    |> manifest()
    |> Enum.find(&("nav" in &1.properties))
    |> nav_entries(epub)
  end

  defp nav_entries(nil, _epub), do: []

  defp nav_entries(%{entry: entry}, epub) do
    case document(epub, entry) do
      {:ok, binary} ->
        binary
        |> Html.parse()
        |> Html.nav_links()
        |> Enum.map(&%{title: &1.title, depth: &1.depth, target: resolve(entry, &1.href)})

      {:error, _reason} ->
        []
    end
  end

  defp entries_or_ncx([], epub) do
    items = manifest(epub)
    ncx_id = ncx_id(epub)

    items
    |> Enum.find(Enum.find(items, &(&1.type == "application/x-dtbncx+xml")), &(&1.id == ncx_id))
    |> ncx_entries(epub)
  end

  defp entries_or_ncx(entries, _epub), do: entries

  defp ncx_id(%__MODULE__{package: package}) do
    case Xml.first(package, "spine") do
      %Xml{attrs: %{"toc" => id}} -> id
      _no_ncx -> :no_ncx
    end
  end

  defp ncx_entries(nil, _epub), do: []

  defp ncx_entries(%{entry: entry}, epub) do
    with {:ok, ncx} <- xml(epub, entry),
         %Xml{} = nav_map <- Xml.first(ncx, "navMap") do
      nav_points(nav_map, entry, 0)
    else
      _no_ncx -> []
    end
  end

  defp nav_points(parent, entry, depth) do
    parent
    |> Xml.children("navPoint")
    |> Enum.flat_map(fn point ->
      nav_point(point, entry, depth) ++ nav_points(point, entry, depth + 1)
    end)
  end

  defp nav_point(point, entry, depth) do
    label = point |> Xml.children("navLabel") |> List.first() |> Xml.text()

    case {label, Xml.children(point, "content")} do
      {title, [%Xml{attrs: %{"src" => source}} | _rest]} when title != "" ->
        [%{title: title, depth: depth, target: resolve(entry, source)}]

      _incomplete ->
        []
    end
  end

  @doc """
  The title of the section `number`: the last entry of the table of contents
  at or before it, since a chapter may span several documents. Nil when none.

  ## Examples

      iex> section_title([%{title: "Chapter 1", section: 2, anchor: nil, depth: 0}], 3)
      "Chapter 1"

      iex> section_title([], 3)
      nil

  """
  def section_title(toc, number) do
    toc
    |> Enum.filter(&(&1.section <= number))
    |> Enum.max_by(& &1.section, fn -> nil end)
    |> entry_title()
  end

  defp entry_title(nil), do: nil
  defp entry_title(%{title: title}), do: title

  @doc """
  The section `number`, from 1, as safe HTML, see
  `Mangalixir.Library.Epub.Html.sanitize/2`. `:image_url` gets the name of an
  image inside the book, and `:section_url` the number of a section and the
  id inside it, or nil.

  ## Examples

      iex> section(epub, 2, image_url: &image_url/1, section_url: &section_url/2)
      {:ok, "<h2>Chapter 1</h2>"}

      iex> section(epub, 99, image_url: &image_url/1, section_url: &section_url/2)
      {:error, :not_found}

  """
  def section(%__MODULE__{sections: sections} = epub, number, opts) when number > 0 do
    sections
    |> Enum.at(number - 1)
    |> section_html(epub, Map.new(opts))
  end

  defp section_html(nil, _epub, _opts), do: {:error, :not_found}

  defp section_html(entry, epub, opts) do
    numbers = section_numbers(epub)

    with {:ok, binary} <- document(epub, entry) do
      binary
      |> Html.parse()
      |> Html.sanitize(
        image_url: &section_image_url(image_entry(epub, entry, &1), opts),
        link_url: &section_link_url(resolve(entry, &1), numbers, opts)
      )
      |> then(&{:ok, &1})
    end
  end

  defp section_image_url(nil, _opts), do: nil
  defp section_image_url(entry, opts), do: opts.image_url.(entry)

  defp section_link_url({entry, anchor}, numbers, opts) when is_map_key(numbers, entry),
    do: numbers |> Map.fetch!(entry) |> opts.section_url.(anchor)

  defp section_link_url(_outside_the_spine, _numbers, _opts), do: nil

  @doc """
  The metadata of the package, as written in it.

  ## Examples

      iex> metadata(epub)
      %{
        title: "Overlord, Vol. 1",
        creators: [%{name: "Kugane Maruyama", role: "aut"}],
        language: "en",
        description: "<p>Momonga…</p>",
        subjects: ["Fantasy"],
        series_index: "1"
      }

  """
  def metadata(%__MODULE__{package: package}) do
    metadata = Xml.first(package, "metadata") || package
    metas = Xml.all(metadata, "meta")

    %{
      title: text(metadata, "title"),
      creators: creators(metadata, metas),
      language: text(metadata, "language"),
      description: text(metadata, "description"),
      subjects: texts(metadata, "subject"),
      series_index: series_index(metas)
    }
  end

  defp text(metadata, name), do: metadata |> Xml.first(name) |> Xml.text()

  defp texts(metadata, name) do
    metadata
    |> Xml.all(name)
    |> Enum.map(&Xml.text/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp creators(metadata, metas) do
    metadata
    |> Xml.all("creator")
    |> Enum.map(&%{name: Xml.text(&1), role: creator_role(&1.attrs, metas)})
    |> Enum.reject(&(&1.name == ""))
  end

  defp creator_role(%{"role" => role}, _metas), do: role
  defp creator_role(%{"id" => id}, metas), do: refined(metas, id, "role")
  defp creator_role(_attrs, _metas), do: nil

  defp refined(metas, id, property) do
    metas
    |> Enum.find(&(&1.attrs["refines"] == "##{id}" and &1.attrs["property"] == property))
    |> refined_text()
  end

  defp refined_text(nil), do: nil
  defp refined_text(meta), do: Xml.text(meta)

  defp series_index(metas) do
    Enum.find_value(metas, &collection_position(&1, metas)) ||
      calibre_index(named_meta(metas, "calibre:series"), metas)
  end

  defp calibre_index(nil = _series, _metas), do: nil
  defp calibre_index(_series, metas), do: named_meta(metas, "calibre:series_index")

  defp named_meta(metas, name) do
    metas
    |> Enum.find(&(&1.attrs["name"] == name))
    |> meta_content()
  end

  defp meta_content(nil), do: nil
  defp meta_content(%Xml{attrs: attrs}), do: attrs["content"]

  defp collection_position(
         %Xml{attrs: %{"property" => "belongs-to-collection", "id" => id}},
         metas
       ),
       do: refined(metas, id, "group-position")

  defp collection_position(_meta, _metas), do: nil

  @doc """
  The entry and the id a link of the document `base` points to, as
  `{entry, id}`, with a nil id when it has none. Nil for a link out of the
  book.

  ## Examples

      iex> resolve("OEBPS/Text/ch1.xhtml", "../Images/a%20b.jpg")
      {"OEBPS/Images/a b.jpg", nil}

      iex> resolve("OEBPS/Text/ch1.xhtml", "#note1")
      {"OEBPS/Text/ch1.xhtml", "note1"}

      iex> resolve("OEBPS/Text/ch1.xhtml", "javascript:alert(1)")
      nil

  """
  def resolve(base, href) do
    ~r/\A\s*(?:[a-z][a-z0-9+.-]*:|\/\/)/i
    |> Regex.match?(href)
    |> resolve(base, href)
  end

  defp resolve(true = _outside?, _base, _href), do: nil

  defp resolve(false = _outside?, base, href) do
    [target | fragment] = href |> String.trim() |> String.split("#", parts: 2)

    {target |> unquote_url() |> join(base), fragment |> List.first() |> anchor()}
  end

  defp anchor(nil), do: nil
  defp anchor(""), do: nil
  defp anchor(fragment), do: unquote_url(fragment)

  defp unquote_url(text) do
    ~r/%([0-9A-Fa-f]{2})/
    |> Regex.replace(text, fn _escape, hex -> <<String.to_integer(hex, 16)>> end)
    |> valid_or(text)
  end

  defp valid_or(decoded, text) do
    case String.valid?(decoded) do
      true -> decoded
      false -> text
    end
  end

  defp join("", base), do: base
  defp join("/" <> target, _base), do: normalize(target)
  defp join(target, base), do: base |> Path.dirname() |> Path.join(target) |> normalize()

  defp normalize(path) do
    path
    |> String.split("/", trim: true)
    |> Enum.reduce([], &path_segment/2)
    |> Enum.reverse()
    |> Enum.join("/")
  end

  defp path_segment(".", segments), do: segments
  defp path_segment("..", segments), do: Enum.drop(segments, 1)
  defp path_segment(segment, segments), do: [segment | segments]
end
