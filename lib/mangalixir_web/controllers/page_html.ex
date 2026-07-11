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

  def manga_field_option_label("tag", name), do: tag_label(name)
  def manga_field_option_label(_kind, name), do: manga_text(name)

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
    "/tags/" <> URI.encode(name, &URI.char_unreserved?/1)
  end

  def admin_scope?(%{user: %{role: :admin}}), do: true
  def admin_scope?(_scope), do: false

  def manga_kind_label("artist"), do: "Artists"
  def manga_kind_label("tag"), do: "Tags"
  def manga_kind_label("circle"), do: "Circles"
  def manga_kind_label("type"), do: "Types"
  def manga_kind_label("language"), do: "Languages"
  def manga_kind_label("character"), do: "Characters"
  def manga_kind_label("series"), do: "Series"
  def manga_kind_label(kind), do: kind

  def tag_dom_id(name) when is_binary(name) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_-]+/u, "-")
      |> String.trim("-")

    if slug == "", do: "tag", else: "tag-#{slug}"
  end

  def delete_manga_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga)
  end

  def delete_manga_field_form do
    Phoenix.Component.to_form(%{}, as: :delete_manga_field)
  end
end
