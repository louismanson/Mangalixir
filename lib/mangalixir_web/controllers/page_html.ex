defmodule MangalixirWeb.PageHTML do
  @moduledoc """
  This module contains pages rendered by PageController.

  See the `page_html` directory for all templates available.
  """
  use MangalixirWeb, :html

  alias Mangalixir.Accounts.Scope
  alias Mangalixir.Library
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries

  embed_templates "page_html/*"
  embed_templates "page_html/components/*"

  @doc """
  One row of a manga's details: a label and its linked values.
  """
  attr :label, :string, required: true
  attr :id, :string, default: nil
  slot :inner_block, required: true

  def info_row(assigns)

  @doc """
  True for a manga whose pages live in a folder of the library scan, which
  the admin changes on disk instead of uploading.
  """
  def scanned_manga?(%Manga{} = manga), do: Manga.scanned?(manga)

  def scanned_manga?(_manga), do: false

  @doc """
  True for a saved manga that isn't an official chapter: chapters take the
  metadata of their series.
  """
  def identifiable_manga?(%Manga{id: id, original_series_id: nil}) when not is_nil(id), do: true
  def identifiable_manga?(_manga), do: false

  @doc """
  The previous and next links of a page of mangas, which keep the rest of the
  query, such as the search.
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
  """
  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :icon, :string, default: "hero-book-open"
  slot :inner_block, required: true
  slot :action

  def empty_state(assigns)

  @doc """
  A manga cover card: cover with its badges, title and byline.
  """
  attr :manga, :map, required: true
  attr :id, :string, required: true
  attr :link_id, :string, default: nil
  attr :rest, :global

  def manga_card(assigns)

  @doc """
  An original series cover card linking to its chapters.
  """
  attr :original_series, :map, required: true
  attr :id, :string, required: true
  attr :rest, :global

  def original_series_card(assigns)

  @doc """
  A manga or chapter label on one line. When it ends with the chapter number,
  only the name is cut short, so "Naruto 5" reads "Nar… 5" in narrow spaces.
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

  def language_code(language) when is_binary(language) do
    language
    |> String.trim()
    |> String.slice(0, 2)
    |> String.upcase()
  end

  def language_code(_language), do: ""

  @doc """
  The flag shown next to a manga's language, if the language is known.
  """
  attr :language, :string, default: nil
  attr :id, :string, default: nil
  attr :class, :any, default: nil

  def language_flag(assigns)

  # Language names, in English, Spanish or native script, and ISO codes mapped
  # to the country whose flag best stands for them. Languages spoken across the
  # Americas use an American flag; the European variants keep their own. Keys
  # are normalized by `normalize_language/1`.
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

  def language_flag_emoji(language) when is_binary(language) do
    @language_countries
    |> Map.get(normalize_language(language))
    |> country_flag_emoji()
  end

  def language_flag_emoji(_language), do: nil

  # Lowercases, drops accents and collapses spaces, so "Español", "español"
  # and " espanol " match the same key. NFC afterwards puts Hangul back
  # together after the NFD split.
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

  # A flag emoji is the country code spelled with regional indicator symbols.
  defp country_flag_emoji(nil), do: nil

  defp country_flag_emoji(country_code) do
    country_code
    |> String.to_charlist()
    |> Enum.map(&(&1 - ?A + 0x1F1E6))
    |> List.to_string()
  end

  def manga_collection_text(value) when is_list(value) and value != [] do
    Enum.map_join(value, ", ", &manga_text/1)
  end

  def manga_collection_text(_value), do: gettext("N/A")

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

  def manga_kind_label_text(manga) do
    cond do
      original_chapter?(manga) -> chapter_badge_label(manga)
      manga.type not in [nil, ""] -> manga_text(manga.type)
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
  """
  def reader_pages_label([page], count),
    do: gettext("Page %{page} of %{count}", page: page, count: count)

  def reader_pages_label([first, last], count),
    do: gettext("Pages %{first}–%{last} of %{count}", first: first, last: last, count: count)

  @doc """
  The arrow icon that points to the `:next` or `:previous` page in the
  reading direction, `"rtl"` or `"ltr"`.
  """
  def reader_arrow(step, direction), do: step |> reader_side(direction) |> arrow_icon()

  @doc """
  The arrow key that turns to the `:next` or `:previous` page in the reading
  direction, for `aria-keyshortcuts`. The reader's script follows it too.
  """
  def reader_key(step, direction), do: step |> reader_side(direction) |> arrow_key()

  defp reader_side(:next, "rtl"), do: :left
  defp reader_side(:next, "ltr"), do: :right
  defp reader_side(:previous, "rtl"), do: :right
  defp reader_side(:previous, "ltr"), do: :left

  # Spelled out in full so Tailwind finds the icon classes.
  defp arrow_icon(:left), do: "hero-arrow-left"
  defp arrow_icon(:right), do: "hero-arrow-right"

  defp arrow_key(:left), do: "ArrowLeft"
  defp arrow_key(:right), do: "ArrowRight"

  @doc """
  Groups metadata values under the first letter of their label, like the
  index at the back of a book. Anything that is not a letter goes under "#".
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

  def manga_field_options(manga_fields, kind) do
    manga_fields
    |> Map.get(kind, [])
    |> Enum.map(&{manga_field_option_label(kind, &1.name), &1.name})
  end

  def original_series_options(original_series) do
    Enum.map(original_series, &{original_series_title(&1), &1.id})
  end

  @doc """
  Options for the parodied "Series" select: original series, names already used
  by other mangas, and the values currently selected in the form.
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

  def original_series_title(%{display_title: display_title})
      when is_binary(display_title) and display_title != "" do
    display_title
  end

  def original_series_title(%{name: name}), do: manga_text(name)
  def original_series_title(_), do: ""

  def original_series_cover(%{cover: cover}) when is_binary(cover) and cover != "", do: cover

  def original_series_cover(%{chapters: chapters}) when is_list(chapters) do
    Enum.find_value(chapters, fn manga ->
      case manga.files do
        [first_file | _] -> first_file
        _ -> nil
      end
    end)
  end

  def original_series_cover(_), do: nil

  def original_series_status_label("finished"), do: gettext("Finished")
  def original_series_status_label(_), do: gettext("Ongoing")

  def original_series_status_class("finished"), do: "chip-finished"
  def original_series_status_class(_), do: "chip-ongoing"

  def original_series_status_text_class("finished"), do: "text-status-finished"
  def original_series_status_text_class(_), do: "text-status-ongoing"

  def manga_status(%{finished: true}), do: "finished"
  def manga_status(_), do: "ongoing"

  def original_chapter?(manga), do: Manga.original_chapter?(manga)

  @doc """
  The color of the kind badge on a manga card: the series color for an
  official chapter, the accent for a doujinshi, the plain badge for anything else.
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
  The icon shown before the kind on a manga card badge, a heart for a doujinshi.
  """
  def manga_kind_badge_icon(manga) do
    case manga_kind_badge_class(manga) do
      "badge-doujinshi" -> "hero-heart-micro"
      _class -> nil
    end
  end

  def parody?(manga), do: Manga.parody?(manga)

  def chapter_badge_label(%{chapter_number: chapter_number}) when not is_nil(chapter_number) do
    gettext("Chapter %{num}", num: chapter_number_text(chapter_number))
  end

  def chapter_badge_label(_), do: gettext("Chapter")

  @doc """
  A chapter number without trailing zeros: 1.0 reads "1", 10.5 stays "10.5".
  """
  def chapter_number_text(%Decimal{} = number) do
    number
    |> Decimal.normalize()
    |> Decimal.to_string(:normal)
  end

  def chapter_label(%{chapter_number: chapter_number, title: title})
      when not is_nil(chapter_number) do
    title
    |> chapter_title_kind(chapter_number)
    |> chapter_label_text(chapter_number, title)
  end

  def chapter_label(%{title: title}), do: manga_text(title)
  def chapter_label(_), do: ""

  @doc """
  Splits `chapter_label/1` into the name and the trailing chapter number, so
  the name can be truncated while the number stays visible. Custom chapter
  titles and standalone mangas have no trailing number: `{label, nil}`.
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

  # Imports may have stored the number in either form ("1.0" or "1")
  defp chapter_number_texts(chapter_number),
    do: Enum.uniq([to_string(chapter_number), chapter_number_text(chapter_number)])

  defp generic_chapter_title?(title, number_texts) do
    number_texts
    |> Enum.flat_map(&["Capítulo #{&1}", "Chapter #{&1}"])
    |> Enum.member?(title)
  end

  # A title that already ends with its chapter number, such as the default
  # "Naruto 5", reads fine on its own.
  defp numbered_chapter_title?(title, number_texts) do
    trimmed_title = String.trim(title)
    Enum.any?(number_texts, &String.ends_with?(trimmed_title, " #{&1}"))
  end

  defp chapter_label_text(:generic, chapter_number, _title),
    do: gettext("Chapter %{number}", number: chapter_number_text(chapter_number))

  defp chapter_label_text(:numbered, _chapter_number, title), do: manga_text(title)

  defp chapter_label_text(:custom, chapter_number, title),
    do:
      "#{gettext("Chapter %{number}", number: chapter_number_text(chapter_number))} - #{manga_text(title)}"

  def manga_field_option_label("tag", name), do: tag_label(name)
  def manga_field_option_label(_kind, name), do: manga_text(name)

  def manga_field_value_label("tag", name), do: tag_label(name)
  def manga_field_value_label(_kind, name), do: manga_text(name)

  def tag_label(name) when is_binary(name) do
    name
    |> String.split(":", parts: 2)
    |> List.last()
    |> manga_text()
  end

  def tag_label(name), do: name

  def tag_gender("female:" <> _name), do: "female"
  def tag_gender("male:" <> _name), do: "male"
  def tag_gender(_name), do: nil

  def tag_gender_icon("female"), do: "♀"
  def tag_gender_icon("male"), do: "♂"
  def tag_gender_icon(_gender), do: nil

  def tag_gender_label("female"), do: gettext("Female")
  def tag_gender_label("male"), do: gettext("Male")
  def tag_gender_label(_gender), do: gettext("General")

  def tag_gender_symbol_class(_gender), do: "align-baseline font-black text-current"

  def tag_path(name) when is_binary(name) do
    manga_field_value_path("tag", name)
  end

  def series_path(name) when is_binary(name) do
    manga_field_value_path("series", name)
  end

  def manga_field_index_path("artist"), do: ~p"/artists"
  def manga_field_index_path("tag"), do: ~p"/tags"
  def manga_field_index_path("circle"), do: ~p"/circles"
  def manga_field_index_path("type"), do: ~p"/types"
  def manga_field_index_path("language"), do: ~p"/languages"
  def manga_field_index_path("character"), do: ~p"/characters"
  def manga_field_index_path("series"), do: ~p"/series"
  def manga_field_index_path("original_series"), do: ~p"/original-series"

  def manga_field_value_path(kind, name) when is_binary(name) do
    manga_field_index_path(kind) <> "/" <> URI.encode(name, &URI.char_unreserved?/1)
  end

  def manga_kind_label("artist"), do: gettext("Artists")
  def manga_kind_label("tag"), do: gettext("Tags")
  def manga_kind_label("circle"), do: gettext("Circles")
  def manga_kind_label("type"), do: gettext("Types")
  def manga_kind_label("language"), do: gettext("Languages")
  def manga_kind_label("character"), do: gettext("Characters")
  def manga_kind_label("series"), do: gettext("Series")
  def manga_kind_label("original_series"), do: gettext("Original series")
  def manga_kind_label(kind), do: kind

  # Adult mode calls the original series "Series" and the series "Doujinshi".
  # The second argument is `@adult_mode`.
  def manga_kind_label("series", true), do: pgettext("plural", "Doujinshi")
  def manga_kind_label("original_series", true), do: gettext("Series")
  def manga_kind_label(kind, _adult_mode), do: manga_kind_label(kind)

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

  def manga_kind_empty_description(kind, adult_mode) do
    gettext("Create %{kind} fields from the admin catalog to make them available here.",
      kind: manga_kind_singular_label(kind, adult_mode)
    )
  end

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

  def manga_kind_icon("artist"), do: "hero-user"
  def manga_kind_icon("tag"), do: "hero-tag"
  def manga_kind_icon("circle"), do: "hero-users"
  def manga_kind_icon("type"), do: "hero-rectangle-stack"
  def manga_kind_icon("language"), do: "hero-language"
  def manga_kind_icon("character"), do: "hero-sparkles"
  def manga_kind_icon("series"), do: "hero-film"
  def manga_kind_icon("original_series"), do: "hero-book-open"
  def manga_kind_icon(_kind), do: "hero-bookmark"

  def manga_kind_page_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-page"
  def manga_kind_count_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-count"
  def manga_kind_list_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-list"
  def manga_kind_empty_dom_id(kind), do: "empty-#{manga_kind_route_prefix(kind)}-list"
  def manga_kind_empty_admin_dom_id(kind), do: "empty-#{manga_kind_route_prefix(kind)}-admin-link"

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

  attr :form, Phoenix.HTML.Form, required: true
  attr :statuses, :list, required: true
  attr :languages, :list, required: true, doc: "the language manga fields"
  attr :series_names, :list, required: true, doc: "the series names parodies use"
  attr :adult_mode, :boolean, required: true

  def original_series_form_fields(assigns)

  @doc """
  Options for the alternative names of a series: the series names parodies
  already use, plus the current names, so a name typed earlier stays.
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
  """
  def original_series_language_options(languages, current) do
    languages
    |> Enum.map(& &1.name)
    |> Enum.concat(List.wrap(current))
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.uniq()
    |> Enum.map(&{manga_field_option_label("language", &1), &1})
  end

  # Adult mode calls parodies doujinshi. The first argument is `@adult_mode`.
  # English uses "doujinshi" for one and many, the contexts let other languages
  # tell them apart.

  def parody_label(true), do: pgettext("singular", "Doujinshi")
  def parody_label(false), do: gettext("Parody")

  def parodies_label(true), do: pgettext("plural", "Doujinshi")
  def parodies_label(false), do: gettext("Parodies")

  def parody_count_label(true, count), do: ngettext("1 doujinshi", "%{count} doujinshi", count)
  def parody_count_label(false, count), do: ngettext("1 parody", "%{count} parodies", count)

  def no_parodies_title(true), do: gettext("No doujinshi for this series yet")
  def no_parodies_title(false), do: gettext("No parodies for this series yet")

  def no_parodies_description(true),
    do:
      gettext(
        "There are no independent doujinshi registered for this series. You can read the original manga chapters directly."
      )

  def no_parodies_description(false),
    do:
      gettext(
        "There are no independent parodies registered for this series. You can read the original manga chapters directly."
      )

  def original_series_intro(true),
    do:
      gettext(
        "Base works that official chapters belong to. Mangas whose Series field references it by name are linked automatically as doujinshi once it exists."
      )

  def original_series_intro(false),
    do:
      gettext(
        "Base works that official chapters belong to. Mangas whose Series field references it by name are linked automatically as parodies once it exists."
      )

  def empty_original_series_description(true),
    do: gettext("Create one to group its official chapters and the doujinshi that reference it.")

  def empty_original_series_description(false),
    do: gettext("Create one to group its official chapters and the parodies that reference it.")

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

  def original_series_alternative_names_hint(true),
    do:
      gettext(
        "Other names of the work, such as its Japanese title. Doujinshi that list any of them in their Series field belong to this series too."
      )

  def original_series_alternative_names_hint(false),
    do:
      gettext(
        "Other names of the work, such as its Japanese title. Parodies that list any of them in their Series field belong to this series too."
      )

  @doc """
  The confirmation before deleting a manga: its title and what happens to its
  files on disk. A manga the library scan found loses its original folder or
  archive, so the text says how to keep it.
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
        "Its original archive in the library, %{path}, is deleted from disk too. To keep it, move it out of the library and run a library scan instead.",
        path: path
      )

  defp scanned_files_text(false = _archive?, path),
    do:
      gettext(
        "Its original folder in the library, %{path}, is deleted from disk with all its pages. To keep it, move it out of the library and run a library scan instead.",
        path: path
      )

  def delete_manga_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga)
  end

  def delete_original_series_form do
    Phoenix.Component.to_form(%{}, as: :delete_original_series)
  end

  def delete_manga_field_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga_field)
  end

  @doc """
  The metadata admin URL for a list, search and page, leaving defaults out.
  """
  def manga_fields_path(kind, search \\ "", page \\ 1) do
    query =
      [kind: kind, q: search, page: page]
      |> Enum.reject(fn {_key, value} -> value in ["", 1] end)

    ~p"/admin/manga-fields?#{query}"
  end
end
