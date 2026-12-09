defmodule MangalixirWeb.PageHTML do
  @moduledoc """
  The pages of `MangalixirWeb.PageController` and the helpers their
  templates use. The continue reading section of the home page is filled in
  by the browser from what the device has been reading.
  """
  use MangalixirWeb, :html

  alias Mangalixir.Accounts.Scope
  alias Mangalixir.Library
  alias Mangalixir.Library.Epub.Html
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries

  embed_templates "page_html/*"
  embed_templates "page_html/components/*"

  @doc """
  One row of a manga's details: a label and its linked values.

  ## Examples

      <.info_row id="manga-artists" label={gettext("Artists")}>
        <.link navigate={~p"/artists/oda_eiichiro"}>Oda Eiichiro</.link>
      </.info_row>

  """
  attr :label, :string, required: true
  attr :id, :string, default: nil
  slot :inner_block, required: true

  def info_row(assigns)

  @doc """
  True for a manga whose pages live in a folder of the library scan, which
  the admin changes on disk instead of uploading.

  ## Examples

      iex> scanned_manga?(%Manga{id: 12, source_path: "Naruto/Chapter 5"})
      true

      iex> scanned_manga?(nil)
      false

  """
  def scanned_manga?(%Manga{} = manga), do: Manga.scanned?(manga)

  def scanned_manga?(_manga), do: false

  @doc """
  True for a saved manga that isn't an official chapter: chapters take the
  metadata of their series.

  ## Examples

      iex> identifiable_manga?(%Manga{id: 12})
      true

      iex> identifiable_manga?(%Manga{id: 12, original_series_id: 3})
      false

  """
  def identifiable_manga?(%Manga{format: "ebook"}), do: false
  def identifiable_manga?(%Manga{id: id, original_series_id: nil}) when not is_nil(id), do: true
  def identifiable_manga?(_manga), do: false

  @doc """
  The previous and next links of a page of mangas, which keep the rest of the
  query, such as the search.

  ## Examples

      <.pagination id="mangas-pagination" conn={@conn} pagination={@pagination} />

  """
  attr :id, :string, required: true
  attr :conn, Plug.Conn, required: true
  attr :pagination, Mangalixir.Pagination, required: true

  def pagination(assigns)

  defp page_path(conn, page) do
    conn.query_params
    |> Map.delete("page")
    |> put_page_param(page)
    |> then(&Phoenix.Controller.current_path(conn, &1))
  end

  defp put_page_param(params, 1), do: params
  defp put_page_param(params, page), do: Map.put(params, "page", page)

  @doc """
  An empty state: an icon, what is missing and what to do next.

  ## Examples

      <.empty_state id="empty-mangas" title={gettext("No mangas yet")}>
        {gettext("Upload one from the admin.")}
        <:action><.link navigate={~p"/admin/mangas/new"}>{gettext("Upload")}</.link></:action>
      </.empty_state>

  """
  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :icon, :string, default: "hero-book-open"
  slot :inner_block, required: true
  slot :action

  def empty_state(assigns)

  @doc ~S"""
  A manga cover card: cover with its badges, title and byline.

  ## Examples

      <.manga_card id={"manga-#{manga.id}"} manga={manga} />

  """
  attr :manga, :map, required: true
  attr :id, :string, required: true
  attr :link_id, :string, default: nil
  attr :rest, :global

  def manga_card(assigns)

  @doc ~S"""
  An original series cover card linking to its chapters.

  ## Examples

      <.original_series_card id={"original-series-#{series.id}"} original_series={series} />

  """
  attr :original_series, :map, required: true
  attr :id, :string, required: true
  attr :rest, :global

  def original_series_card(assigns)

  @doc """
  The table of contents of an ebook, as links to its sections. `current` is
  the section being read, if any.

  ## Examples

      <.ebook_contents id="manga-contents" manga={manga} contents={contents} />

  """
  attr :id, :string, required: true
  attr :manga, :map, required: true
  attr :contents, :list, required: true
  attr :current, :integer, default: nil
  attr :class, :any, default: nil

  def ebook_contents(assigns)

  @doc """
  The entry of the table of contents that holds the section being read: the
  last one at or before it.

  ## Examples

      iex> current_entry([%{section: 1}, %{section: 3}], 2)
      %{section: 1}

      iex> current_entry([%{section: 1}], nil)
      nil

  """
  def current_entry(_contents, nil), do: nil

  def current_entry(contents, section) do
    contents
    |> Enum.filter(&(&1.section <= section))
    |> Enum.max_by(& &1.section, fn -> nil end)
  end

  @doc """
  The reader URL of an entry of the table of contents.

  ## Examples

      iex> contents_path(%Manga{id: 12}, %{section: 3, anchor: nil})
      "/mangas/12/pages/3"

      iex> contents_path(%Manga{id: 12}, %{section: 3, anchor: "part2"})
      "/mangas/12/pages/3#book-part2"

  """
  def contents_path(manga, %{section: section, anchor: nil}),
    do: ~p"/mangas/#{manga}/pages/#{section}"

  def contents_path(manga, %{anchor: anchor} = entry),
    do: contents_path(manga, %{entry | anchor: nil}) <> "#" <> URI.encode(Html.book_id(anchor))

  @doc """
  The title of an entry of the table of contents, or its section number when
  the book names none.

  ## Examples

      iex> contents_label(%{title: "Prologue", section: 2})
      "Prologue"

      iex> contents_label(%{title: nil, section: 2})
      "Section 2"

  """
  def contents_label(%{title: nil, section: section}),
    do: gettext("Section %{number}", number: section)

  def contents_label(%{title: title}), do: title

  @doc """
  The reader's position in an ebook.

  ## Examples

      iex> reader_section_label("Prologue", 2, 14)
      "Prologue · 2 of 14"

      iex> reader_section_label(nil, 2, 14)
      "Section 2 of 14"

  """
  def reader_section_label(nil, number, count),
    do: gettext("Section %{number} of %{count}", number: number, count: count)

  def reader_section_label(title, number, count),
    do: gettext("%{title} · %{number} of %{count}", title: title, number: number, count: count)

  @doc """
  True for a manga of text, such as a light novel.

  ## Examples

      iex> ebook?(%Manga{format: "ebook"})
      true

  """
  def ebook?(manga), do: Manga.ebook?(manga)

  @doc """
  The cover of a manga, see `Mangalixir.Mangas.Manga.cover/1`.

  ## Examples

      iex> manga_cover(%Manga{files: ["/uploads/mangas/12/0001.jpg"]})
      "/uploads/mangas/12/0001.jpg"

      iex> manga_cover(%Manga{files: []})
      nil

  """
  def manga_cover(manga), do: Manga.cover(manga)

  @doc """
  The thumbnail of a library image, for covers and galleries, see
  `MangalixirWeb.Thumbnails`. Any other URL is kept.

  ## Examples

      iex> thumb("/uploads/Naruto/Chapter%205.cbz/001.jpg")
      "/thumbs/Naruto/Chapter%205.cbz/001.jpg"

      iex> thumb(nil)
      nil

  """
  def thumb("/uploads/" <> path), do: "/thumbs/" <> path
  def thumb(url), do: url

  @doc """
  How long a manga is: its pages, or its sections when it is an ebook.

  ## Examples

      iex> manga_length(%Manga{files: ["1.jpg", "2.jpg"]})
      "2 pages"

      iex> manga_length(%Manga{format: "ebook", files: ["1.xhtml", "2.xhtml"]})
      "2 sections"

  """
  def manga_length(%{format: "ebook", files: files}),
    do: ngettext("1 section", "%{count} sections", length(files))

  def manga_length(%{files: files}), do: ngettext("1 page", "%{count} pages", length(files))

  @doc """
  What an original series holds: its chapters, its novels, or both.

  ## Examples

      iex> series_contents_labels(%OriginalSeries{chapter_count: 12, novel_count: 3})
      ["12 chapters", "3 novels"]

      iex> series_contents_labels(%OriginalSeries{chapter_count: 0, novel_count: 3})
      ["3 novels"]

  """
  def series_contents_labels(%{chapter_count: chapters, novel_count: 0}),
    do: [ngettext("1 chapter", "%{count} chapters", chapters)]

  def series_contents_labels(%{chapter_count: 0, novel_count: novels}),
    do: [ngettext("1 novel", "%{count} novels", novels)]

  def series_contents_labels(%{chapter_count: chapters, novel_count: novels}) do
    [
      ngettext("1 chapter", "%{count} chapters", chapters),
      ngettext("1 novel", "%{count} novels", novels)
    ]
  end

  @doc """
  The views of the page of an original series: its chapters, its novels when
  it has any, and its parodies while they are shown. A series that only has
  novels has no view of chapters.

  ## Examples

      iex> series_views(%OriginalSeries{chapter_count: 12, novel_count: 3}, true)
      [:original_chapters, :novels, :parodies]

      iex> series_views(%OriginalSeries{chapter_count: 0, novel_count: 3}, false)
      [:novels]

  """
  def series_views(%{chapter_count: chapters, novel_count: novels}, show_parodies) do
    [
      {:original_chapters, chapters > 0 or novels == 0},
      {:novels, novels > 0},
      {:parodies, show_parodies}
    ]
    |> Enum.filter(&elem(&1, 1))
    |> Keyword.keys()
  end

  @doc """
  The label of a view of an original series.

  ## Examples

      iex> series_view_label(:novels, false)
      "Novels"

  """
  def series_view_label(:original_chapters, _adult_mode), do: gettext("Original chapters")
  def series_view_label(:novels, _adult_mode), do: gettext("Novels")
  def series_view_label(:parodies, adult_mode), do: parodies_label(adult_mode)

  @doc """
  How many mangas a view of an original series has.

  ## Examples

      iex> series_view_count(:novels, %OriginalSeries{novel_count: 3})
      3

  """
  def series_view_count(:original_chapters, %{chapter_count: count}), do: count
  def series_view_count(:novels, %{novel_count: count}), do: count
  def series_view_count(:parodies, %{parody_count: count}), do: count

  @doc """
  The URL of a view of an original series.

  ## Examples

      iex> series_view_path(:novels, %OriginalSeries{name: "naruto"})
      "/original-series/naruto?view=novels"

  """
  def series_view_path(:original_chapters, %{name: name}), do: ~p"/original-series/#{name}"
  def series_view_path(:novels, %{name: name}), do: ~p"/original-series/#{name}?view=novels"
  def series_view_path(:parodies, %{name: name}), do: ~p"/original-series/#{name}?view=parodies"

  @doc """
  What to read of an original series without parodies: its chapters, or its
  novels when it only has those.

  ## Examples

      iex> parodies_alternative_label(%OriginalSeries{chapter_count: 12})
      "View original chapters (12)"

      iex> parodies_alternative_label(%OriginalSeries{chapter_count: 0, novel_count: 3})
      "View novels (3)"

  """
  def parodies_alternative_label(%{chapter_count: 0, novel_count: novels}) when novels > 0,
    do: gettext("View novels (%{count})", count: novels)

  def parodies_alternative_label(%{chapter_count: chapters}),
    do: gettext("View original chapters (%{count})", count: chapters)

  @doc """
  The DOM id of the link to a view of an original series.

  ## Examples

      iex> series_view_link_id(:original_chapters)
      "series-view-original-chapters-link"

  """
  def series_view_link_id(:original_chapters), do: "series-view-original-chapters-link"
  def series_view_link_id(:novels), do: "series-view-novels-link"
  def series_view_link_id(:parodies), do: "series-view-parodies-link"

  @doc """
  A manga or chapter label on one line. When it ends with the chapter number,
  only the name is cut short, so "Naruto 5" reads "Nar… 5" in narrow spaces.

  ## Examples

      <.chapter_title id="chapter-title" manga={manga} class="text-sm" />

  """
  attr :manga, :map, required: true
  attr :id, :string, default: nil
  attr :class, :any, default: nil

  def chapter_title(assigns) do
    {name, number} = chapter_label_parts(assigns.manga)

    assigns
    |> assign(label: chapter_label(assigns.manga), name: name, number: number)
    |> chapter_title_parts()
  end

  @doc """
  Standalone mangas and original series in one list, most recent first.

  A series counts as recent as its newest chapter. Without series the mangas
  keep their order, so chapter lists stay sorted by number.

  ## Examples

      iex> library_items([manga], [])
      [{:manga, manga}]

      iex> library_items([older_manga], [series_with_new_chapter])
      [{:original_series, series_with_new_chapter}, {:manga, older_manga}]

  """
  def library_items(mangas, []), do: Enum.map(mangas, &{:manga, &1})

  def library_items(mangas, original_series_list) do
    (Enum.map(mangas, &{:manga, &1}) ++ Enum.map(original_series_list, &{:original_series, &1}))
    |> Enum.sort_by(&library_item_date/1, {:desc, DateTime})
  end

  defp library_item_date({:manga, manga}), do: manga.inserted_at

  defp library_item_date({:original_series, %{latest_chapter_at: nil} = original_series}),
    do: original_series.inserted_at

  defp library_item_date({:original_series, original_series}),
    do: DateTime.from_naive!(original_series.latest_chapter_at, "Etc/UTC")

  @doc """
  The first two letters of a language, in capitals.

  ## Examples

      iex> language_code("japanese")
      "JA"

      iex> language_code(nil)
      ""

  """
  def language_code(language) when is_binary(language) do
    language
    |> String.trim()
    |> String.slice(0, 2)
    |> String.upcase()
  end

  def language_code(_language), do: ""

  @doc """
  The flag shown next to a manga's language, if the language is known.

  ## Examples

      <.language_flag id="manga-language-flag" language={@manga.language} />

  """
  attr :language, :string, default: nil
  attr :id, :string, default: nil
  attr :class, :any, default: nil

  def language_flag(assigns)

  @language_countries %{
    "english" => "US",
    "ingles" => "US",
    "en" => "US",
    "eng" => "US",
    "en-us" => "US",
    "british english" => "GB",
    "ingles britanico" => "GB",
    "en-gb" => "GB",
    "spanish" => "MX",
    "espanol" => "MX",
    "es" => "MX",
    "spa" => "MX",
    "castellano" => "ES",
    "espanol de espana" => "ES",
    "es-es" => "ES",
    "latino" => "MX",
    "espanol latino" => "MX",
    "latin american spanish" => "MX",
    "es-la" => "MX",
    "es-419" => "MX",
    "es-mx" => "MX",
    "japanese" => "JP",
    "japones" => "JP",
    "日本語" => "JP",
    "ja" => "JP",
    "jp" => "JP",
    "korean" => "KR",
    "coreano" => "KR",
    "한국어" => "KR",
    "ko" => "KR",
    "kr" => "KR",
    "chinese" => "CN",
    "chino" => "CN",
    "中文" => "CN",
    "zh" => "CN",
    "french" => "FR",
    "frances" => "FR",
    "francais" => "FR",
    "fr" => "FR",
    "german" => "DE",
    "aleman" => "DE",
    "deutsch" => "DE",
    "de" => "DE",
    "italian" => "IT",
    "italiano" => "IT",
    "it" => "IT",
    "portuguese" => "BR",
    "portugues" => "BR",
    "pt" => "BR",
    "portugues de portugal" => "PT",
    "european portuguese" => "PT",
    "pt-pt" => "PT",
    "brazilian portuguese" => "BR",
    "portugues brasileno" => "BR",
    "portugues de brasil" => "BR",
    "pt-br" => "BR",
    "russian" => "RU",
    "ruso" => "RU",
    "ru" => "RU",
    "thai" => "TH",
    "tailandes" => "TH",
    "th" => "TH",
    "vietnamese" => "VN",
    "vietnamita" => "VN",
    "vi" => "VN",
    "indonesian" => "ID",
    "indonesio" => "ID",
    "id" => "ID",
    "filipino" => "PH",
    "tagalog" => "PH",
    "polish" => "PL",
    "polaco" => "PL",
    "pl" => "PL",
    "turkish" => "TR",
    "turco" => "TR",
    "tr" => "TR",
    "ukrainian" => "UA",
    "ucraniano" => "UA",
    "dutch" => "NL",
    "neerlandes" => "NL",
    "holandes" => "NL",
    "nl" => "NL",
    "arabic" => "SA",
    "arabe" => "SA",
    "ar" => "SA"
  }

  @doc """
  The flag emoji of the country that best stands for a language, written in
  English, Spanish, its own script or as an ISO code. Case, accents and
  spaces don't count. Languages spoken across the Americas use an American
  flag; the European variants keep their own.

  ## Examples

      iex> language_flag_emoji("Español")
      "🇲🇽"

      iex> language_flag_emoji("castellano")
      "🇪🇸"

      iex> language_flag_emoji("klingon")
      nil

  """
  def language_flag_emoji(language) when is_binary(language) do
    @language_countries
    |> Map.get(normalize_language(language))
    |> country_flag_emoji()
  end

  def language_flag_emoji(_language), do: nil

  defp normalize_language(language) do
    language
    |> String.trim()
    |> String.downcase()
    |> String.replace("_", " ")
    |> String.split(~r/\s+/u, trim: true)
    |> Enum.join(" ")
    |> :unicode.characters_to_nfd_binary()
    |> String.replace(~r/\p{Mn}/u, "")
    |> :unicode.characters_to_nfc_binary()
  end

  defp country_flag_emoji(nil), do: nil

  defp country_flag_emoji(country_code) do
    country_code
    |> String.to_charlist()
    |> Enum.map(&(&1 - ?A + 0x1F1E6))
    |> List.to_string()
  end

  @doc """
  A list of values as one readable text, or "N/A" when it is empty.

  ## Examples

      iex> manga_collection_text(["oda_eiichiro", "boichi"])
      "Oda Eiichiro, Boichi"

      iex> manga_collection_text([])
      "N/A"

  """
  def manga_collection_text(value) when is_list(value) and value != [] do
    Enum.map_join(value, ", ", &manga_text/1)
  end

  def manga_collection_text(_value), do: gettext("N/A")

  @doc """
  A stored value as readable text: spaces for underscores and each word
  capitalized, or "N/A" when it is blank.

  ## Examples

      iex> manga_text("rent_a_girlfriend")
      "Rent A Girlfriend"

      iex> manga_text(nil)
      "N/A"

  """
  def manga_text(value) when is_binary(value) and value != "" do
    case String.trim(value) do
      "" ->
        gettext("N/A")

      trimmed_value ->
        trimmed_value
        |> String.replace("_", " ")
        |> String.split(~r/\s+/, trim: true)
        |> Enum.map_join(" ", &String.capitalize/1)
    end
  end

  def manga_text(_value), do: gettext("N/A")

  @doc """
  The kind badge of a manga card: the chapter of an official chapter, else
  its type, or that it is a novel, else nil.

  ## Examples

      iex> manga_kind_label_text(%Manga{original_series_id: 3, chapter_number: Decimal.new("5")})
      "Chapter 5"

      iex> manga_kind_label_text(%Manga{type: "doujinshi"})
      "Doujinshi"

  """
  def manga_kind_label_text(manga) do
    cond do
      original_chapter?(manga) -> chapter_badge_label(manga)
      manga.type not in [nil, ""] -> manga_text(manga.type)
      ebook?(manga) -> gettext("Novel")
      true -> nil
    end
  end

  @doc """
  Groups gallery pages as the reader shows them, for the `"single"` or
  `"double"` page mode.

  In two-page spreads, page 1 faces the inside of the cover, so a blank takes
  the other side of the first spread; every spread after it pairs an even page
  with the following odd page. The template lays them out in the reading
  direction.

  ## Examples

      iex> manga_spreads([{"a.jpg", 1}, {"b.jpg", 2}, {"c.jpg", 3}], "double")
      [[:blank, {"a.jpg", 1}], [{"b.jpg", 2}, {"c.jpg", 3}]]

      iex> manga_spreads([{"a.jpg", 1}, {"b.jpg", 2}], "single")
      [[{"a.jpg", 1}], [{"b.jpg", 2}]]

  """
  def manga_spreads(gallery_files, "single"), do: Enum.map(gallery_files, &[&1])

  def manga_spreads(gallery_files, "double") do
    gallery_files
    |> Enum.chunk_by(fn {_file, index} -> div(index, 2) end)
    |> Enum.map(fn
      [{_file, 1} = page] -> [:blank, page]
      [page] -> [page, :blank]
      pages -> pages
    end)
  end

  @doc """
  How the manga gallery lays out its pages, for the reader's page mode and
  direction, and how many pages a section holds.

  ## Examples

      iex> manga_gallery_layout_label("double", "rtl", 40)
      "Shown as spreads, right to left · up to 40 per section"

  """
  def manga_gallery_layout_label("double", "rtl", count),
    do: gettext("Shown as spreads, right to left · up to %{count} per section", count: count)

  def manga_gallery_layout_label("double", "ltr", count),
    do: gettext("Shown as spreads, left to right · up to %{count} per section", count: count)

  def manga_gallery_layout_label("single", "rtl", count),
    do:
      gettext("Shown one page at a time, right to left · up to %{count} per section",
        count: count
      )

  def manga_gallery_layout_label("single", "ltr", count),
    do:
      gettext("Shown one page at a time, left to right · up to %{count} per section",
        count: count
      )

  @doc """
  The reader's position: the page, or the two pages of a spread, out of the
  manga's page count.

  ## Examples

      iex> reader_pages_label([3], 20)
      "Page 3 of 20"

      iex> reader_pages_label([2, 3], 20)
      "Pages 2–3 of 20"

  """
  def reader_pages_label([page], count),
    do: gettext("Page %{page} of %{count}", page: page, count: count)

  def reader_pages_label([first, last], count),
    do: gettext("Pages %{first}–%{last} of %{count}", first: first, last: last, count: count)

  @doc """
  The arrow icon that points to the `:next` or `:previous` page in the
  reading direction, `"rtl"` or `"ltr"`. The icon names are written in full
  so Tailwind finds them.

  ## Examples

      iex> reader_arrow(:next, "rtl")
      "hero-arrow-left"

      iex> reader_arrow(:next, "ltr")
      "hero-arrow-right"

  """
  def reader_arrow(step, direction), do: step |> reader_side(direction) |> arrow_icon()

  @doc """
  The arrow key that turns to the `:next` or `:previous` page in the reading
  direction, for `aria-keyshortcuts`. The reader's script follows it too.

  ## Examples

      iex> reader_key(:previous, "rtl")
      "ArrowRight"

  """
  def reader_key(step, direction), do: step |> reader_side(direction) |> arrow_key()

  defp reader_side(:next, "rtl"), do: :left
  defp reader_side(:next, "ltr"), do: :right
  defp reader_side(:previous, "rtl"), do: :right
  defp reader_side(:previous, "ltr"), do: :left

  defp arrow_icon(:left), do: "hero-arrow-left"
  defp arrow_icon(:right), do: "hero-arrow-right"

  defp arrow_key(:left), do: "ArrowLeft"
  defp arrow_key(:right), do: "ArrowRight"

  @doc """
  Groups metadata values under the first letter of their label, like the
  index at the back of a book. Anything that is not a letter goes under "#".

  ## Examples

      iex> index_letters([%MangaField{name: "comedy"}, %MangaField{name: "4koma"}], "tag")
      [{"C", [%MangaField{name: "comedy"}]}, {"#", [%MangaField{name: "4koma"}]}]

  """
  def index_letters(fields, kind) do
    fields
    |> Enum.group_by(&index_letter(manga_field_value_label(kind, &1.name)))
    |> Enum.sort_by(fn {letter, _fields} -> {letter == "#", letter} end)
  end

  defp index_letter(label) do
    case Regex.run(~r/^\p{L}/u, String.upcase(label)) do
      [letter] -> letter
      nil -> "#"
    end
  end

  @doc """
  JSON map of original series id to the artist options credited on its chapters,
  used to fill the artists select when an original series is chosen.

  ## Examples

      iex> original_series_artists_json([%OriginalSeries{id: 3, author: "Oda Eiichiro"}])
      ~s({"3":[{"label":"Oda Eiichiro","value":"oda_eiichiro"}]})

  """
  def original_series_artists_json(original_series) do
    original_series
    |> Map.new(&{&1.id, original_series_artist_options(&1)})
    |> Jason.encode!()
  end

  defp original_series_artist_options(original_series) do
    original_series
    |> OriginalSeries.artist_names()
    |> Enum.map(&%{value: &1, label: manga_field_option_label("artist", &1)})
  end

  @doc """
  The `{label, value}` options of a select for the catalog values of `kind`.

  ## Examples

      iex> manga_field_options(%{"tag" => [%MangaField{name: "female:glasses"}]}, "tag")
      [{"Glasses", "female:glasses"}]

  """
  def manga_field_options(manga_fields, kind) do
    manga_fields
    |> Map.get(kind, [])
    |> Enum.map(&{manga_field_option_label(kind, &1.name), &1.name})
  end

  @doc """
  The `{title, id}` options of the original series select.

  ## Examples

      iex> original_series_options([%OriginalSeries{id: 3, display_title: "Naruto"}])
      [{"Naruto", 3}]

  """
  def original_series_options(original_series) do
    Enum.map(original_series, &{original_series_title(&1), &1.id})
  end

  @doc """
  Options for the parodied "Series" select: original series, names already used
  by other mangas, and the values currently selected in the form.

  ## Examples

      iex> series_options([%OriginalSeries{name: "naruto", display_title: "Naruto"}], ["bleach"], [])
      [{"Bleach", "bleach"}, {"Naruto", "naruto"}]

  """
  def series_options(original_series, series_names, selected) do
    original_series_options = Enum.map(original_series, &{original_series_title(&1), &1.name})
    known_names = MapSet.new(original_series_options, &elem(&1, 1))

    extra_options =
      (series_names ++ List.wrap(selected))
      |> Enum.reject(&(&1 in [nil, ""] or MapSet.member?(known_names, &1)))
      |> Enum.uniq()
      |> Enum.map(&{manga_text(&1), &1})

    Enum.sort_by(original_series_options ++ extra_options, &String.downcase(elem(&1, 0)))
  end

  @doc """
  The title of an original series: its display title, or else its name.

  ## Examples

      iex> original_series_title(%OriginalSeries{name: "one_piece", display_title: "ONE PIECE"})
      "ONE PIECE"

      iex> original_series_title(%OriginalSeries{name: "one_piece"})
      "One Piece"

  """
  def original_series_title(%{display_title: display_title})
      when is_binary(display_title) and display_title != "" do
    display_title
  end

  def original_series_title(%{name: name}), do: manga_text(name)
  def original_series_title(_), do: ""

  @doc """
  The cover of an original series, or else the one of its first chapter that
  has any.

  ## Examples

      iex> original_series_cover(%OriginalSeries{cover: "/uploads/series/naruto.jpg"})
      "/uploads/series/naruto.jpg"

      iex> original_series_cover(%OriginalSeries{chapters: [%Manga{files: ["/uploads/mangas/12/001.jpg"]}]})
      "/uploads/mangas/12/001.jpg"

  """
  def original_series_cover(%{cover: cover}) when is_binary(cover) and cover != "", do: cover

  def original_series_cover(%{chapters: chapters}) when is_list(chapters),
    do: Enum.find_value(chapters, &Manga.cover/1)

  def original_series_cover(_), do: nil

  @doc """
  The label of a publishing status.

  ## Examples

      iex> original_series_status_label("finished")
      "Finished"

      iex> original_series_status_label("ongoing")
      "Ongoing"

  """
  def original_series_status_label("finished"), do: gettext("Finished")
  def original_series_status_label(_), do: gettext("Ongoing")

  @doc """
  The chip class of a publishing status.

  ## Examples

      iex> original_series_status_class("finished")
      "chip-finished"

  """
  def original_series_status_class("finished"), do: "chip-finished"
  def original_series_status_class(_), do: "chip-ongoing"

  @doc """
  The text color class of a publishing status.

  ## Examples

      iex> original_series_status_text_class("ongoing")
      "text-status-ongoing"

  """
  def original_series_status_text_class("finished"), do: "text-status-finished"
  def original_series_status_text_class(_), do: "text-status-ongoing"

  @doc """
  The publishing status of a manga.

  ## Examples

      iex> manga_status(%Manga{finished: true})
      "finished"

      iex> manga_status(%Manga{finished: false})
      "ongoing"

  """
  def manga_status(%{finished: true}), do: "finished"
  def manga_status(_), do: "ongoing"

  @doc """
  True for an official chapter of an original series.

  ## Examples

      iex> original_chapter?(%Manga{original_series_id: 3})
      true

  """
  def original_chapter?(manga), do: Manga.original_chapter?(manga)

  @doc """
  The color of the kind badge on a manga card: the series color for an
  official chapter, the accent for a doujinshi, the plain badge for anything else.

  ## Examples

      iex> manga_kind_badge_class(%Manga{original_series_id: 3})
      "badge-series"

      iex> manga_kind_badge_class(%Manga{type: "Doujinshi"})
      "badge-doujinshi"

      iex> manga_kind_badge_class(%Manga{type: "manga"})
      nil

  """
  def manga_kind_badge_class(manga),
    do: manga |> original_chapter?() |> kind_badge_class(manga.type)

  defp kind_badge_class(true, _type), do: "badge-series"

  defp kind_badge_class(false, type) when is_binary(type),
    do: type |> String.trim() |> String.downcase() |> type_badge_class()

  defp kind_badge_class(false, _type), do: nil

  defp type_badge_class("doujinshi"), do: "badge-doujinshi"
  defp type_badge_class(_type), do: nil

  @doc """
  The icon shown before the kind on a manga card badge: a book for an ebook, a
  heart for a doujinshi.

  ## Examples

      iex> manga_kind_badge_icon(%Manga{type: "doujinshi"})
      "hero-heart-micro"

      iex> manga_kind_badge_icon(%Manga{type: "manga"})
      nil

  """
  def manga_kind_badge_icon(%{format: "ebook"}), do: "hero-book-open-micro"

  def manga_kind_badge_icon(manga) do
    case manga_kind_badge_class(manga) do
      "badge-doujinshi" -> "hero-heart-micro"
      _class -> nil
    end
  end

  @doc """
  True for a manga that names the series it parodies.

  ## Examples

      iex> parody?(%Manga{series: ["naruto"]})
      true

  """
  def parody?(manga), do: Manga.parody?(manga)

  @doc """
  The chapter badge of an official chapter.

  ## Examples

      iex> chapter_badge_label(%Manga{chapter_number: Decimal.new("5.0")})
      "Chapter 5"

      iex> chapter_badge_label(%Manga{format: "ebook", chapter_number: Decimal.new("5.0")})
      "Volume 5"

      iex> chapter_badge_label(%Manga{})
      "Chapter"

  """
  def chapter_badge_label(%{chapter_number: chapter_number} = manga)
      when not is_nil(chapter_number),
      do: numbered_label(manga)

  def chapter_badge_label(%{format: "ebook"}), do: gettext("Novel")
  def chapter_badge_label(_), do: gettext("Chapter")

  defp numbered_label(%{format: "ebook", chapter_number: number}),
    do: gettext("Volume %{num}", num: chapter_number_text(number))

  defp numbered_label(%{chapter_number: number}),
    do: gettext("Chapter %{num}", num: chapter_number_text(number))

  @doc """
  A chapter number without trailing zeros.

  ## Examples

      iex> chapter_number_text(Decimal.new("1.0"))
      "1"

      iex> chapter_number_text(Decimal.new("10.5"))
      "10.5"

  """
  def chapter_number_text(%Decimal{} = number) do
    number
    |> Decimal.normalize()
    |> Decimal.to_string(:normal)
  end

  @doc """
  The label of a manga or chapter. A chapter titled "Chapter 5", or not at
  all, reads "Chapter 5"; one whose title already ends with its number, such
  as "Naruto 5", reads as is; any other title follows the chapter number.

  ## Examples

      iex> chapter_label(%Manga{chapter_number: Decimal.new("5"), title: "Naruto 5"})
      "Naruto 5"

      iex> chapter_label(%Manga{chapter_number: Decimal.new("5"), title: "The test"})
      "Chapter 5 - The Test"

      iex> chapter_label(%Manga{format: "ebook", chapter_number: Decimal.new("5"), title: "The test"})
      "Volume 5 - The Test"

      iex> chapter_label(%Manga{title: "one_shot"})
      "One Shot"

  """
  def chapter_label(%{chapter_number: chapter_number, title: title} = manga)
      when not is_nil(chapter_number) do
    title
    |> chapter_title_kind(chapter_number)
    |> chapter_label_text(manga)
  end

  def chapter_label(%{title: title}), do: manga_text(title)
  def chapter_label(_), do: ""

  @doc """
  Splits `chapter_label/1` into the name and the trailing chapter number, so
  the name can be truncated while the number stays visible. Custom chapter
  titles and standalone mangas have no trailing number.

  ## Examples

      iex> chapter_label_parts(%Manga{chapter_number: Decimal.new("5"), title: "Naruto 5"})
      {"Naruto", "5"}

      iex> chapter_label_parts(%Manga{title: "One Shot"})
      {"One Shot", nil}

  """
  def chapter_label_parts(%{chapter_number: chapter_number, title: title} = manga)
      when not is_nil(chapter_number) do
    title
    |> chapter_title_kind(chapter_number)
    |> split_chapter_label(chapter_label(manga))
  end

  def chapter_label_parts(manga), do: {chapter_label(manga), nil}

  defp split_chapter_label(:custom, label), do: {label, nil}

  defp split_chapter_label(_generic_or_numbered, label) do
    label
    |> String.split(~r/\s+/u, trim: true)
    |> Enum.split(-1)
    |> chapter_label_split(label)
  end

  defp chapter_label_split({[_ | _] = words, [number]}, _label),
    do: {Enum.join(words, " "), number}

  defp chapter_label_split(_single_word, label), do: {label, nil}

  defp chapter_title_kind(title, _chapter_number) when title in [nil, ""], do: :generic

  defp chapter_title_kind(title, chapter_number) do
    number_texts = chapter_number_texts(chapter_number)

    cond do
      generic_chapter_title?(title, number_texts) -> :generic
      numbered_chapter_title?(title, number_texts) -> :numbered
      true -> :custom
    end
  end

  defp chapter_number_texts(chapter_number),
    do: Enum.uniq([to_string(chapter_number), chapter_number_text(chapter_number)])

  defp generic_chapter_title?(title, number_texts) do
    number_texts
    |> Enum.flat_map(&["Capítulo #{&1}", "Chapter #{&1}", "Volumen #{&1}", "Volume #{&1}"])
    |> Enum.member?(title)
  end

  defp numbered_chapter_title?(title, number_texts) do
    trimmed_title = String.trim(title)
    Enum.any?(number_texts, &String.ends_with?(trimmed_title, " #{&1}"))
  end

  defp chapter_label_text(:generic, manga), do: numbered_label(manga)
  defp chapter_label_text(:numbered, %{title: title}), do: manga_text(title)

  defp chapter_label_text(:custom, %{title: title} = manga),
    do: "#{numbered_label(manga)} - #{manga_text(title)}"

  @doc """
  The label of a catalog value in a select.

  ## Examples

      iex> manga_field_option_label("tag", "female:big_glasses")
      "Big Glasses"

      iex> manga_field_option_label("artist", "oda_eiichiro")
      "Oda Eiichiro"

  """
  def manga_field_option_label("tag", name), do: tag_label(name)
  def manga_field_option_label(_kind, name), do: manga_text(name)

  @doc """
  The label of a catalog value in a list.

  ## Examples

      iex> manga_field_value_label("tag", "female:big_glasses")
      "Big Glasses"

  """
  def manga_field_value_label("tag", name), do: tag_label(name)
  def manga_field_value_label(_kind, name), do: manga_text(name)

  @doc """
  The label of a tag, without its namespace.

  ## Examples

      iex> tag_label("female:big_glasses")
      "Big Glasses"

      iex> tag_label("comedy")
      "Comedy"

  """
  def tag_label(name) when is_binary(name) do
    name
    |> String.split(":", parts: 2)
    |> List.last()
    |> manga_text()
  end

  def tag_label(name), do: name

  @doc """
  The gender namespace of a tag, or nil.

  ## Examples

      iex> tag_gender("female:glasses")
      "female"

      iex> tag_gender("comedy")
      nil

  """
  def tag_gender("female:" <> _name), do: "female"
  def tag_gender("male:" <> _name), do: "male"
  def tag_gender(_name), do: nil

  @doc """
  The symbol of a tag gender, or nil.

  ## Examples

      iex> tag_gender_icon("female")
      "♀"

  """
  def tag_gender_icon("female"), do: "♀"
  def tag_gender_icon("male"), do: "♂"
  def tag_gender_icon(_gender), do: nil

  @doc """
  The label of a tag gender.

  ## Examples

      iex> tag_gender_label("male")
      "Male"

      iex> tag_gender_label(nil)
      "General"

  """
  def tag_gender_label("female"), do: gettext("Female")
  def tag_gender_label("male"), do: gettext("Male")
  def tag_gender_label(_gender), do: gettext("General")

  @doc """
  The classes of a tag gender symbol.

  ## Examples

      iex> tag_gender_symbol_class("female")
      "align-baseline font-black text-current"

  """
  def tag_gender_symbol_class(_gender), do: "align-baseline font-black text-current"

  @doc """
  The page of a tag.

  ## Examples

      iex> tag_path("female:big glasses")
      "/tags/female%3Abig%20glasses"

  """
  def tag_path(name) when is_binary(name) do
    manga_field_value_path("tag", name)
  end

  @doc """
  The page of a parodied series.

  ## Examples

      iex> series_path("naruto")
      "/series/naruto"

  """
  def series_path(name) when is_binary(name) do
    manga_field_value_path("series", name)
  end

  @doc """
  The page that lists the values of a kind.

  ## Examples

      iex> manga_field_index_path("original_series")
      "/original-series"

  """
  def manga_field_index_path("artist"), do: ~p"/artists"
  def manga_field_index_path("tag"), do: ~p"/tags"
  def manga_field_index_path("circle"), do: ~p"/circles"
  def manga_field_index_path("type"), do: ~p"/types"
  def manga_field_index_path("language"), do: ~p"/languages"
  def manga_field_index_path("character"), do: ~p"/characters"
  def manga_field_index_path("series"), do: ~p"/series"
  def manga_field_index_path("original_series"), do: ~p"/original-series"

  @doc """
  The page of one value of a kind.

  ## Examples

      iex> manga_field_value_path("artist", "oda_eiichiro")
      "/artists/oda_eiichiro"

  """
  def manga_field_value_path(kind, name) when is_binary(name) do
    manga_field_index_path(kind) <> "/" <> URI.encode(name, &URI.char_unreserved?/1)
  end

  @doc """
  The plural label of a kind. With adult mode, the second argument, the
  original series read "Series" and the series "Doujinshi".

  ## Examples

      iex> manga_kind_label("tag")
      "Tags"

      iex> manga_kind_label("series", true)
      "Doujinshi"

  """
  def manga_kind_label("artist"), do: gettext("Artists")
  def manga_kind_label("tag"), do: gettext("Tags")
  def manga_kind_label("circle"), do: gettext("Circles")
  def manga_kind_label("type"), do: gettext("Types")
  def manga_kind_label("language"), do: gettext("Languages")
  def manga_kind_label("character"), do: gettext("Characters")
  def manga_kind_label("series"), do: gettext("Series")
  def manga_kind_label("original_series"), do: gettext("Original series")
  def manga_kind_label(kind), do: kind

  def manga_kind_label("series", true), do: pgettext("plural", "Doujinshi")
  def manga_kind_label("original_series", true), do: gettext("Series")
  def manga_kind_label(kind, _adult_mode), do: manga_kind_label(kind)

  @doc """
  The singular label of a kind, lowercase, with the adult mode wording of
  `manga_kind_label/2`.

  ## Examples

      iex> manga_kind_singular_label("character")
      "character"

      iex> manga_kind_singular_label("original_series", true)
      "series"

  """
  def manga_kind_singular_label("artist"), do: gettext("artist")
  def manga_kind_singular_label("tag"), do: gettext("tag")
  def manga_kind_singular_label("circle"), do: gettext("circle")
  def manga_kind_singular_label("type"), do: gettext("type")
  def manga_kind_singular_label("language"), do: gettext("language")
  def manga_kind_singular_label("character"), do: gettext("character")
  def manga_kind_singular_label("series"), do: gettext("series")
  def manga_kind_singular_label("original_series"), do: gettext("original series")
  def manga_kind_singular_label(kind), do: kind

  def manga_kind_singular_label("series", true), do: gettext("doujinshi")
  def manga_kind_singular_label("original_series", true), do: gettext("series")
  def manga_kind_singular_label(kind, _adult_mode), do: manga_kind_singular_label(kind)

  @doc """
  The title of an empty list of a kind, with the adult mode wording of
  `manga_kind_label/2`.

  ## Examples

      iex> manga_kind_empty_title("tag")
      "No tags have been created yet"

      iex> manga_kind_empty_title("series", true)
      "No doujinshi have been created yet"

  """
  def manga_kind_empty_title("artist"), do: gettext("No artists have been created yet")
  def manga_kind_empty_title("tag"), do: gettext("No tags have been created yet")
  def manga_kind_empty_title("circle"), do: gettext("No circles have been created yet")
  def manga_kind_empty_title("type"), do: gettext("No types have been created yet")
  def manga_kind_empty_title("language"), do: gettext("No languages have been created yet")
  def manga_kind_empty_title("character"), do: gettext("No characters have been created yet")
  def manga_kind_empty_title("series"), do: gettext("No series have been created yet")

  def manga_kind_empty_title("original_series"),
    do: gettext("No original series have been created yet")

  def manga_kind_empty_title(kind),
    do: gettext("No %{kind} values have been created yet", kind: kind)

  def manga_kind_empty_title("series", true), do: gettext("No doujinshi have been created yet")
  def manga_kind_empty_title("original_series", true), do: manga_kind_empty_title("series")
  def manga_kind_empty_title(kind, _adult_mode), do: manga_kind_empty_title(kind)

  @doc """
  What to do about an empty list of a kind.

  ## Examples

      iex> manga_kind_empty_description("tag", false)
      "Create tag fields from the admin catalog to make them available here."

  """
  def manga_kind_empty_description(kind, adult_mode) do
    gettext("Add %{kind} values in the admin catalog to list them here.",
      kind: manga_kind_singular_label(kind, adult_mode)
    )
  end

  @doc """
  The label of the button that creates values of a kind.

  ## Examples

      iex> manga_kind_create_label("tag")
      "Create tags"

      iex> manga_kind_create_label("original_series", true)
      "Create series"

  """
  def manga_kind_create_label("artist"), do: gettext("Create artists")
  def manga_kind_create_label("tag"), do: gettext("Create tags")
  def manga_kind_create_label("circle"), do: gettext("Create circles")
  def manga_kind_create_label("type"), do: gettext("Create types")
  def manga_kind_create_label("language"), do: gettext("Create languages")
  def manga_kind_create_label("character"), do: gettext("Create characters")
  def manga_kind_create_label("series"), do: gettext("Create series")
  def manga_kind_create_label("original_series"), do: gettext("Create original series")
  def manga_kind_create_label(kind), do: gettext("Create %{kind}", kind: kind)

  def manga_kind_create_label("original_series", true), do: manga_kind_create_label("series")
  def manga_kind_create_label(kind, _adult_mode), do: manga_kind_create_label(kind)

  @doc """
  How many values of a kind there are, with the adult mode wording of
  `manga_kind_label/2`.

  ## Examples

      iex> manga_kind_count_label("tag", 3)
      "3 tags"

      iex> manga_kind_count_label("series", true, 1)
      "1 doujinshi"

  """
  def manga_kind_count_label("artist", count), do: ngettext("1 artist", "%{count} artists", count)

  def manga_kind_count_label("tag", count), do: ngettext("1 tag", "%{count} tags", count)
  def manga_kind_count_label("circle", count), do: ngettext("1 circle", "%{count} circles", count)
  def manga_kind_count_label("type", count), do: ngettext("1 type", "%{count} types", count)

  def manga_kind_count_label("language", count),
    do: ngettext("1 language", "%{count} languages", count)

  def manga_kind_count_label("character", count),
    do: ngettext("1 character", "%{count} characters", count)

  def manga_kind_count_label("series", count), do: ngettext("1 series", "%{count} series", count)

  def manga_kind_count_label("original_series", count),
    do: ngettext("1 original series", "%{count} original series", count)

  def manga_kind_count_label(_kind, count),
    do: ngettext("1 value", "%{count} values", count)

  def manga_kind_count_label("series", true, count),
    do: ngettext("1 doujinshi", "%{count} doujinshi", count)

  def manga_kind_count_label("original_series", true, count),
    do: manga_kind_count_label("series", count)

  def manga_kind_count_label(kind, _adult_mode, count), do: manga_kind_count_label(kind, count)

  @doc """
  The icon of a kind.

  ## Examples

      iex> manga_kind_icon("tag")
      "hero-tag"

  """
  def manga_kind_icon("artist"), do: "hero-user"
  def manga_kind_icon("tag"), do: "hero-tag"
  def manga_kind_icon("circle"), do: "hero-users"
  def manga_kind_icon("type"), do: "hero-rectangle-stack"
  def manga_kind_icon("language"), do: "hero-language"
  def manga_kind_icon("character"), do: "hero-sparkles"
  def manga_kind_icon("series"), do: "hero-film"
  def manga_kind_icon("original_series"), do: "hero-book-open"
  def manga_kind_icon(_kind), do: "hero-bookmark"

  @doc """
  The DOM id of the page that lists a kind.

  ## Examples

      iex> manga_kind_page_dom_id("original_series")
      "original-series-page"

  """
  def manga_kind_page_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-page"

  @doc """
  The DOM id of the count of a kind.

  ## Examples

      iex> manga_kind_count_dom_id("tag")
      "tags-count"

  """
  def manga_kind_count_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-count"

  @doc """
  The DOM id of the list of a kind.

  ## Examples

      iex> manga_kind_list_dom_id("tag")
      "tags-list"

  """
  def manga_kind_list_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-list"

  @doc """
  The DOM id of the empty list of a kind.

  ## Examples

      iex> manga_kind_empty_dom_id("tag")
      "empty-tags-list"

  """
  def manga_kind_empty_dom_id(kind), do: "empty-#{manga_kind_route_prefix(kind)}-list"

  @doc """
  The DOM id of the admin link of an empty list.

  ## Examples

      iex> manga_kind_empty_admin_dom_id("tag")
      "empty-tags-admin-link"

  """
  def manga_kind_empty_admin_dom_id(kind), do: "empty-#{manga_kind_route_prefix(kind)}-admin-link"

  @doc """
  The DOM id of one value of a kind.

  ## Examples

      iex> manga_field_dom_id("tag", "female:Big Glasses")
      "tag-female-big-glasses"

  """
  def manga_field_dom_id(kind, name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_-]+/u, "-")
    |> String.trim("-")
    |> prefixed_dom_id(manga_kind_dom_prefix(kind))
  end

  defp prefixed_dom_id("", dom_prefix), do: dom_prefix
  defp prefixed_dom_id(slug, dom_prefix), do: "#{dom_prefix}-#{slug}"

  defp manga_kind_dom_prefix("artist"), do: "artist"
  defp manga_kind_dom_prefix("tag"), do: "tag"
  defp manga_kind_dom_prefix("circle"), do: "circle"
  defp manga_kind_dom_prefix("type"), do: "type"
  defp manga_kind_dom_prefix("language"), do: "language"
  defp manga_kind_dom_prefix("character"), do: "character"
  defp manga_kind_dom_prefix("series"), do: "series"
  defp manga_kind_dom_prefix("original_series"), do: "original-series"
  defp manga_kind_dom_prefix(kind), do: kind

  defp manga_kind_route_prefix("artist"), do: "artists"
  defp manga_kind_route_prefix("tag"), do: "tags"
  defp manga_kind_route_prefix("circle"), do: "circles"
  defp manga_kind_route_prefix("type"), do: "types"
  defp manga_kind_route_prefix("language"), do: "languages"
  defp manga_kind_route_prefix("character"), do: "characters"
  defp manga_kind_route_prefix("series"), do: "series"
  defp manga_kind_route_prefix("original_series"), do: "original-series"
  defp manga_kind_route_prefix(kind), do: kind

  @doc """
  The fields of the original series form, shared by its new and edit pages.
  The alternative names post an empty value too, so removing every name
  saves.

  ## Examples

      <.original_series_form_fields
        form={@form}
        statuses={@statuses}
        languages={@languages}
        series_names={@series_names}
        adult_mode={@adult_mode}
      />

  """
  attr :form, Phoenix.HTML.Form, required: true
  attr :statuses, :list, required: true
  attr :languages, :list, required: true, doc: "the language manga fields"
  attr :series_names, :list, required: true, doc: "the series names parodies use"
  attr :adult_mode, :boolean, required: true

  def original_series_form_fields(assigns)

  @doc """
  Options for the alternative names of a series: the series names parodies
  already use, plus the current names, so a name typed earlier stays.

  ## Examples

      iex> alternative_name_options(["kanojo_okarishimasu"], ["rental_girlfriend"])
      [{"Kanojo Okarishimasu", "kanojo_okarishimasu"}, {"Rental Girlfriend", "rental_girlfriend"}]

  """
  def alternative_name_options(series_names, selected) do
    series_names
    |> Enum.concat(List.wrap(selected))
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.uniq()
    |> Enum.map(&{manga_text(&1), &1})
    |> Enum.sort_by(&String.downcase(elem(&1, 0)))
  end

  @doc """
  Options for the language of a series: the language manga fields, plus the
  current value when the list does not have it, so saving keeps it.

  ## Examples

      iex> original_series_language_options([%MangaField{name: "english"}], "japanese")
      [{"English", "english"}, {"Japanese", "japanese"}]

  """
  def original_series_language_options(languages, current) do
    languages
    |> Enum.map(& &1.name)
    |> Enum.concat(List.wrap(current))
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.uniq()
    |> Enum.map(&{manga_field_option_label("language", &1), &1})
  end

  @doc """
  The singular label of a parody, "Doujinshi" in adult mode. English uses
  "doujinshi" for one and many; the gettext contexts let other languages
  tell them apart.

  ## Examples

      iex> parody_label(false)
      "Parody"

      iex> parody_label(true)
      "Doujinshi"

  """
  def parody_label(true), do: pgettext("singular", "Doujinshi")
  def parody_label(false), do: gettext("Parody")

  @doc """
  The plural label of parodies, see `parody_label/1`.

  ## Examples

      iex> parodies_label(false)
      "Parodies"

  """
  def parodies_label(true), do: pgettext("plural", "Doujinshi")
  def parodies_label(false), do: gettext("Parodies")

  @doc """
  How many parodies there are, see `parody_label/1`.

  ## Examples

      iex> parody_count_label(false, 2)
      "2 parodies"

      iex> parody_count_label(true, 2)
      "2 doujinshi"

  """
  def parody_count_label(true, count), do: ngettext("1 doujinshi", "%{count} doujinshi", count)
  def parody_count_label(false, count), do: ngettext("1 parody", "%{count} parodies", count)

  @doc """
  The title of a series without parodies, see `parody_label/1`.

  ## Examples

      iex> no_parodies_title(false)
      "No parodies for this series yet"

  """
  def no_parodies_title(true), do: gettext("No doujinshi for this series yet")
  def no_parodies_title(false), do: gettext("No parodies for this series yet")

  @doc """
  What a series without parodies offers instead.

  ## Examples

      iex> no_parodies_description(false)
      "You can read its chapters instead."

  """
  def no_parodies_description(_adult_mode), do: gettext("You can read its chapters instead.")

  @doc """
  The introduction of the original series admin, see `parody_label/1`.

  ## Examples

      iex> original_series_intro(false)
      "The works official chapters belong to. Mangas that name one in their Series field are linked as parodies."

  """
  def original_series_intro(true),
    do:
      gettext(
        "The works official chapters belong to. Mangas that name one in their Series field are linked as doujinshi."
      )

  def original_series_intro(false),
    do:
      gettext(
        "The works official chapters belong to. Mangas that name one in their Series field are linked as parodies."
      )

  @doc """
  What to do when there are no original series, see `parody_label/1`.

  ## Examples

      iex> empty_original_series_description(false)
      "Create one to group its official chapters and the parodies that reference it."

  """
  def empty_original_series_description(true),
    do: gettext("Create one to group its official chapters and the doujinshi that reference it.")

  def empty_original_series_description(false),
    do: gettext("Create one to group its official chapters and the parodies that reference it.")

  @doc """
  The hint of the name field of an original series, see `parody_label/1`.

  ## Examples

      iex> original_series_name_hint(false)
      "Parodies are linked by this name, exactly as it appears in the Series field of info.txt."

  """
  def original_series_name_hint(true),
    do:
      gettext(
        "Doujinshi are linked by this name, exactly as it appears in the Series field of info.txt."
      )

  def original_series_name_hint(false),
    do:
      gettext(
        "Parodies are linked by this name, exactly as it appears in the Series field of info.txt."
      )

  @doc """
  The hint of the alternative names field of an original series, see
  `parody_label/1`.

  ## Examples

      iex> original_series_alternative_names_hint(false)
      "Other names of the work, such as its Japanese title. Parodies that use them belong here too."

  """
  def original_series_alternative_names_hint(true),
    do:
      gettext(
        "Other names of the work, such as its Japanese title. Doujinshi that use them belong here too."
      )

  def original_series_alternative_names_hint(false),
    do:
      gettext(
        "Other names of the work, such as its Japanese title. Parodies that use them belong here too."
      )

  @doc ~S"""
  The confirmation before deleting a manga: its title and what happens to its
  files on disk. A manga the library scan found loses its original folder or
  archive, so the text says how to keep it.

  ## Examples

      iex> delete_manga_confirmation(%Manga{id: 12, title: "One Shot"})
      "Delete “One Shot”?\n\nThe pages uploaded for it are deleted from the server too.\n\nThis can't be undone."

  """
  def delete_manga_confirmation(manga) do
    [
      gettext("Delete “%{title}”?", title: chapter_label(manga)),
      manga |> Manga.scanned?() |> delete_manga_files_text(Manga.source_path(manga)),
      gettext("This can't be undone.")
    ]
    |> Enum.join("\n\n")
  end

  defp delete_manga_files_text(true = _scanned?, path),
    do: path |> Library.archive?() |> scanned_files_text(path)

  defp delete_manga_files_text(false = _scanned?, _path),
    do: gettext("The pages uploaded for it are deleted from the server too.")

  defp scanned_files_text(true = _archive?, path),
    do:
      gettext(
        "Its archive %{path} is deleted from disk too. To keep it, move it out of the library and scan instead.",
        path: path
      )

  defp scanned_files_text(false = _archive?, path),
    do:
      gettext(
        "Its folder %{path} is deleted from disk with all its pages. To keep it, move it out of the library and scan instead.",
        path: path
      )

  @doc """
  The empty form of the delete manga button.

  ## Examples

      iex> delete_manga_form().name
      "delete_manga"

  """
  def delete_manga_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga)
  end

  @doc """
  The empty form of the delete original series button.

  ## Examples

      iex> delete_original_series_form().name
      "delete_original_series"

  """
  def delete_original_series_form do
    Phoenix.Component.to_form(%{}, as: :delete_original_series)
  end

  @doc """
  The empty form of the delete catalog value button.

  ## Examples

      iex> delete_manga_field_form().name
      "delete_manga_field"

  """
  def delete_manga_field_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga_field)
  end

  @doc """
  The metadata admin URL for a list, search and page, leaving defaults out.

  ## Examples

      iex> manga_fields_path("tag", "glasses", 2)
      "/admin/manga-fields?kind=tag&page=2&q=glasses"

      iex> manga_fields_path("tag")
      "/admin/manga-fields?kind=tag"

  """
  def manga_fields_path(kind, search \\ "", page \\ 1) do
    query =
      [kind: kind, q: search, page: page]
      |> Enum.reject(fn {_key, value} -> value in ["", 1] end)

    ~p"/admin/manga-fields?#{query}"
  end
end
