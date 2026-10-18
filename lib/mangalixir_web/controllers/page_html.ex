defmodule MangalixirWeb.PageHTML do
  @moduledoc """
  This module contains pages rendered by PageController.

  See the `page_html` directory for all templates available.
  """
  use MangalixirWeb, :html

  embed_templates "page_html/*"

  def collection_field_value(value) when is_list(value) do
    Enum.join(value, "\n")
  end

  def collection_field_value(value) when is_binary(value), do: value

  def collection_field_value(_value), do: ""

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

  def manga_input_class do
    "h-11 w-full rounded-md border border-zinc-300 bg-white px-3 text-sm text-zinc-950 shadow-sm outline-none transition placeholder:text-zinc-400 focus:border-purple-500 focus:ring-2 focus:ring-purple-500/20"
  end

  def manga_textarea_class do
    "min-h-24 w-full rounded-md border border-zinc-300 bg-white px-3 py-2 text-sm leading-6 text-zinc-950 shadow-sm outline-none transition placeholder:text-zinc-400 focus:border-purple-500 focus:ring-2 focus:ring-purple-500/20"
  end

  def manga_input_error_class do
    "border-rose-500 focus:border-rose-500 focus:ring-rose-500/20"
  end

  def manga_field_options(manga_fields, kind) do
    manga_fields
    |> Map.get(kind, [])
    |> Enum.map(&{manga_field_option_label(kind, &1.name), &1.name})
  end

  def series_options(series) do
    Enum.map(series, &{series_title(&1), &1.id})
  end

  def series_title(%{display_title: display_title})
      when is_binary(display_title) and display_title != "" do
    display_title
  end

  def series_title(%{name: name}), do: manga_text(name)
  def series_title(_), do: ""

  def series_cover(%{cover: cover}) when is_binary(cover) and cover != "", do: cover

  def series_cover(%{mangas: mangas}) when is_list(mangas) do
    Enum.find_value(mangas, fn manga ->
      case manga.files do
        [first_file | _] -> first_file
        _ -> nil
      end
    end)
  end

  def series_cover(_), do: nil

  def series_status_label("finished"), do: gettext("Finished")
  def series_status_label(_), do: gettext("Ongoing")

  alias Mangalixir.Mangas.Manga

  def original_chapter?(manga), do: Manga.original_chapter?(manga)
  def parody?(manga), do: Manga.parody?(manga)
  def standalone_original?(manga), do: Manga.standalone_original?(manga)

  def chapter_badge_label(%{chapter_number: chapter_number}) when not is_nil(chapter_number) do
    gettext("Chapter %{num}", num: chapter_number)
  end

  def chapter_badge_label(_), do: gettext("Chapter")

  def chapter_label(%{chapter_number: chapter_number, title: title})
      when not is_nil(chapter_number) do
    if title in [nil, "", "Capítulo #{chapter_number}", "Chapter #{chapter_number}"] do
      gettext("Chapter %{number}", number: chapter_number)
    else
      "#{gettext("Chapter %{number}", number: chapter_number)} - #{manga_text(title)}"
    end
  end

  def chapter_label(%{title: title}), do: manga_text(title)
  def chapter_label(_), do: ""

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

  def parody_path(name) when is_binary(name) do
    manga_field_value_path("parody", name)
  end

  def manga_field_index_path("artist"), do: ~p"/artists"
  def manga_field_index_path("parody"), do: ~p"/parodies"
  def manga_field_index_path("tag"), do: ~p"/tags"
  def manga_field_index_path("circle"), do: ~p"/circles"
  def manga_field_index_path("type"), do: ~p"/types"
  def manga_field_index_path("language"), do: ~p"/languages"
  def manga_field_index_path("character"), do: ~p"/characters"
  def manga_field_index_path("series"), do: ~p"/series"

  def manga_field_value_path(kind, name) when is_binary(name) do
    manga_field_index_path(kind) <> "/" <> URI.encode(name, &URI.char_unreserved?/1)
  end

  def admin_scope?(%{user: %{role: :admin}}), do: true
  def admin_scope?(_scope), do: false

  def manga_kind_label("artist"), do: "Artists"
  def manga_kind_label("parody"), do: "Parodies"
  def manga_kind_label("tag"), do: "Tags"
  def manga_kind_label("circle"), do: "Circles"
  def manga_kind_label("type"), do: "Types"
  def manga_kind_label("language"), do: "Languages"
  def manga_kind_label("character"), do: "Characters"
  def manga_kind_label("series"), do: "Series"
  def manga_kind_label(kind), do: kind

  def manga_kind_singular_label("artist"), do: gettext("artist")
  def manga_kind_singular_label("parody"), do: gettext("parody")
  def manga_kind_singular_label("tag"), do: gettext("tag")
  def manga_kind_singular_label("circle"), do: gettext("circle")
  def manga_kind_singular_label("type"), do: gettext("type")
  def manga_kind_singular_label("language"), do: gettext("language")
  def manga_kind_singular_label("character"), do: gettext("character")
  def manga_kind_singular_label("series"), do: gettext("series")
  def manga_kind_singular_label(kind), do: kind

  def manga_kind_collection_title("artist"), do: gettext("Created artists")
  def manga_kind_collection_title("parody"), do: gettext("Created parodies")
  def manga_kind_collection_title("tag"), do: gettext("Created tags")
  def manga_kind_collection_title("circle"), do: gettext("Created circles")
  def manga_kind_collection_title("type"), do: gettext("Created types")
  def manga_kind_collection_title("language"), do: gettext("Created languages")
  def manga_kind_collection_title("character"), do: gettext("Created characters")
  def manga_kind_collection_title("series"), do: gettext("Created series")
  def manga_kind_collection_title(kind), do: manga_kind_label(kind)

  def manga_kind_collection_description("tag") do
    gettext("Review the tag catalog used to organize the manga library.")
  end

  def manga_kind_collection_description(kind) do
    gettext("Review the %{kind} catalog used to organize the manga library.",
      kind: manga_kind_singular_label(kind)
    )
  end

  def manga_kind_empty_title("artist"), do: gettext("No artists have been created yet")
  def manga_kind_empty_title("parody"), do: gettext("No parodies have been created yet")
  def manga_kind_empty_title("tag"), do: gettext("No tags have been created yet")
  def manga_kind_empty_title("circle"), do: gettext("No circles have been created yet")
  def manga_kind_empty_title("type"), do: gettext("No types have been created yet")
  def manga_kind_empty_title("language"), do: gettext("No languages have been created yet")
  def manga_kind_empty_title("character"), do: gettext("No characters have been created yet")
  def manga_kind_empty_title("series"), do: gettext("No series have been created yet")

  def manga_kind_empty_title(kind),
    do: gettext("No %{kind} values have been created yet", kind: kind)

  def manga_kind_empty_description(kind) do
    gettext("Create %{kind} fields from the admin catalog to make them available here.",
      kind: manga_kind_singular_label(kind)
    )
  end

  def manga_kind_create_label("artist"), do: gettext("Create artists")
  def manga_kind_create_label("parody"), do: gettext("Create parodies")
  def manga_kind_create_label("tag"), do: gettext("Create tags")
  def manga_kind_create_label("circle"), do: gettext("Create circles")
  def manga_kind_create_label("type"), do: gettext("Create types")
  def manga_kind_create_label("language"), do: gettext("Create languages")
  def manga_kind_create_label("character"), do: gettext("Create characters")
  def manga_kind_create_label("series"), do: gettext("Create series")
  def manga_kind_create_label(kind), do: gettext("Create %{kind}", kind: kind)

  def manga_kind_count_label("artist", count), do: ngettext("1 artist", "%{count} artists", count)

  def manga_kind_count_label("parody", count),
    do: ngettext("1 parody", "%{count} parodies", count)

  def manga_kind_count_label("tag", count), do: ngettext("1 tag", "%{count} tags", count)
  def manga_kind_count_label("circle", count), do: ngettext("1 circle", "%{count} circles", count)
  def manga_kind_count_label("type", count), do: ngettext("1 type", "%{count} types", count)

  def manga_kind_count_label("language", count),
    do: ngettext("1 language", "%{count} languages", count)

  def manga_kind_count_label("character", count),
    do: ngettext("1 character", "%{count} characters", count)

  def manga_kind_count_label("series", count), do: ngettext("1 series", "%{count} series", count)

  def manga_kind_count_label(_kind, count),
    do: ngettext("1 value", "%{count} values", count)

  def manga_kind_icon("artist"), do: "hero-user"
  def manga_kind_icon("parody"), do: "hero-film"
  def manga_kind_icon("tag"), do: "hero-tag"
  def manga_kind_icon("circle"), do: "hero-users"
  def manga_kind_icon("type"), do: "hero-rectangle-stack"
  def manga_kind_icon("language"), do: "hero-language"
  def manga_kind_icon("character"), do: "hero-sparkles"
  def manga_kind_icon("series"), do: "hero-film"
  def manga_kind_icon(_kind), do: "hero-bookmark"

  def manga_kind_page_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-page"
  def manga_kind_count_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-count"
  def manga_kind_list_dom_id(kind), do: "#{manga_kind_route_prefix(kind)}-list"
  def manga_kind_empty_dom_id(kind), do: "empty-#{manga_kind_route_prefix(kind)}-list"
  def manga_kind_empty_admin_dom_id(kind), do: "empty-#{manga_kind_route_prefix(kind)}-admin-link"

  def manga_kind_back_dom_id("tag"), do: "back-to-library-from-tags-link"

  def manga_kind_back_dom_id(kind),
    do: "back-to-library-from-#{manga_kind_route_prefix(kind)}-link"

  def tag_dom_id(name) when is_binary(name) do
    manga_field_dom_id("tag", name)
  end

  def manga_field_dom_id(kind, name) when is_binary(name) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_-]+/u, "-")
      |> String.trim("-")

    dom_prefix = manga_kind_dom_prefix(kind)

    if slug == "", do: dom_prefix, else: "#{dom_prefix}-#{slug}"
  end

  defp manga_kind_dom_prefix("artist"), do: "artist"
  defp manga_kind_dom_prefix("parody"), do: "parody"
  defp manga_kind_dom_prefix("tag"), do: "tag"
  defp manga_kind_dom_prefix("circle"), do: "circle"
  defp manga_kind_dom_prefix("type"), do: "type"
  defp manga_kind_dom_prefix("language"), do: "language"
  defp manga_kind_dom_prefix("character"), do: "character"
  defp manga_kind_dom_prefix("series"), do: "series"
  defp manga_kind_dom_prefix(kind), do: kind

  defp manga_kind_route_prefix("artist"), do: "artists"
  defp manga_kind_route_prefix("parody"), do: "parodies"
  defp manga_kind_route_prefix("tag"), do: "tags"
  defp manga_kind_route_prefix("circle"), do: "circles"
  defp manga_kind_route_prefix("type"), do: "types"
  defp manga_kind_route_prefix("language"), do: "languages"
  defp manga_kind_route_prefix("character"), do: "characters"
  defp manga_kind_route_prefix("series"), do: "series"
  defp manga_kind_route_prefix(kind), do: kind

  def delete_manga_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga)
  end

  def delete_manga_field_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga_field)
  end
end
