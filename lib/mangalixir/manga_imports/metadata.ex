defmodule Mangalixir.MangaImports.Metadata do
  @moduledoc """
  Reads manga metadata from a folder name, such as `[Artist] Title (123)`,
  and from the `info.txt` file of the folder, then fills the blank params of a
  manga with it. Both the uploads and the library scan use it.
  """

  alias Mangalixir.MangaFields

  @image_extensions ~w(.jpg .jpeg .png .gif .webp .avif)

  @full_folder_name ~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)\s+\((?<id>\d+)\)\s*(?:\[[^\]]+\])?\s*$/u
  @artist_folder_name ~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)\s*$/u
  @chapter_marker ~r/(?<!\p{L})(?:chapter|chap|ch|cap[íi]tulo|cap|c(?=\d)|episodio|episode|ep|#)\.?\s*(\d+(?:\.\d+)?)/iu
  @japanese_chapter ~r/第\s*(\d+(?:\.\d+)?)\s*[話话章回]/u
  @volume_marker ~r/(?<!\p{L})(?:volume|vol|tomo)\.?\s*(\d+(?:\.\d+)?)/iu
  @bare_number ~r/^\s*(\d+(?:\.\d+)?)\s*$/u
  @standalone_number ~r/(?<![\p{L}\d.])(\d+(?:\.\d+)?)(?![\p{L}\d])/u
  @bracketed ~r/\[[^\]]*\]|\([^)]*\)|\{[^}]*\}/u
  @structured_folder_name ~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)(?:\s+\((?<id>\d+)\))?\s*(?:\[[^\]]+\])?\s*$/u

  @doc """
  The file extensions of the pages a manga can have.

  ## Examples

      iex> image_extensions()
      [".jpg", ".jpeg", ".png", ".gif", ".webp", ".avif"]

  """
  def image_extensions, do: @image_extensions

  @doc """
  True for the file names of the pages a manga can have.

  ## Examples

      iex> image_file?("001.JPG")
      true

      iex> image_file?("info.txt")
      false

  """
  def image_file?(filename) when is_binary(filename),
    do: String.downcase(Path.extname(filename)) in @image_extensions

  def image_file?(_filename), do: false

  @doc """
  True when the folder name follows one of the formats the app reads, so it
  says more than a plain title.

  ## Examples

      iex> structured_folder_name?("[Oda] One Piece (123)")
      true

      iex> structured_folder_name?("One Piece")
      false

  """
  def structured_folder_name?(segment) when is_binary(segment) do
    Regex.match?(@structured_folder_name, segment) or not is_nil(parse_chapter_number(segment))
  end

  def structured_folder_name?(_segment), do: false

  @doc """
  The metadata in a folder name: `[Artist] Title (id)`, `[Artist] Title`, a
  chapter such as `Chapter 5`, or else the plain title.

  ## Examples

      iex> parse_folder_name("[Oda] One Piece (123)")
      %{id: 123, artists: ["Oda"], title: "One Piece"}

      iex> parse_folder_name("Chapter 5")
      %{chapter_number: Decimal.new("5"), chapter_folder_title: "Chapter 5"}

      iex> parse_folder_name("One Piece")
      %{title: "One Piece"}

  """
  def parse_folder_name(folder_name) when is_binary(folder_name) do
    cond do
      result = parse_full_folder_match(folder_name) ->
        result

      result = parse_artist_folder_match(folder_name) ->
        result

      chapter = parse_chapter_number(folder_name) ->
        %{chapter_number: chapter, chapter_folder_title: String.trim(folder_name)}

      String.trim(folder_name) != "" ->
        %{title: String.trim(folder_name)}

      true ->
        %{}
    end
  end

  def parse_folder_name(_folder_name), do: %{}

  defp parse_full_folder_match(folder_name) do
    case Regex.named_captures(@full_folder_name, folder_name) do
      %{"artist" => artist, "id" => id, "title" => title} ->
        folder_metadata(String.trim(artist), String.trim(title), %{id: String.to_integer(id)})

      _no_match ->
        nil
    end
  end

  defp parse_artist_folder_match(folder_name) do
    case Regex.named_captures(@artist_folder_name, folder_name) do
      %{"artist" => artist, "title" => title} ->
        folder_metadata(String.trim(artist), String.trim(title), %{})

      _no_match ->
        nil
    end
  end

  defp folder_metadata("", _title, _metadata), do: nil
  defp folder_metadata(_artist, "", _metadata), do: nil

  defp folder_metadata(artist, title, metadata),
    do: Map.merge(metadata, %{artists: [artist], title: title})

  @doc """
  The chapter number a text names: `Chapter 5`, `Ch.5`, `Cap. 12.5`,
  `Capítulo 3`, `c005`, `#5`, `Ep 5`, `第5話`, a volume such as `Vol 2` when no
  chapter is named, or a text that is only a number, such as `007`.

  The markers stand at the start of a word, so `Watch 3` names no chapter.

  ## Examples

      iex> parse_chapter_number("Cap. 12.5")
      Decimal.new("12.5")

      iex> parse_chapter_number("第5話")
      Decimal.new("5")

      iex> parse_chapter_number("Watch 3")
      nil

  """
  def parse_chapter_number(text) when is_binary(text) do
    [@chapter_marker, @japanese_chapter, @volume_marker, @bare_number]
    |> Enum.find_value(&captured_number(&1, text))
  end

  def parse_chapter_number(_text), do: nil

  @doc """
  The chapter number of a folder inside the folder of a series, known by
  `series_names`. Besides what `parse_chapter_number/1` reads, it takes the
  last number of the name, out of the series names and of anything between
  brackets.

  ## Examples

      iex> parse_series_chapter_number("Naruto 001 [Group]", ["Naruto"])
      Decimal.new("001")

      iex> parse_series_chapter_number("Kaiju No. 8 Extra", ["Kaiju No. 8"])
      nil

  """
  def parse_series_chapter_number(text, series_names) when is_binary(text) do
    text
    |> parse_chapter_number()
    |> chapter_or_last_number(text, series_names)
  end

  def parse_series_chapter_number(_text, _series_names), do: nil

  defp chapter_or_last_number(nil, text, series_names) do
    series_names
    |> Enum.reduce(String.replace(text, @bracketed, " "), &remove_name/2)
    |> then(&Regex.scan(@standalone_number, &1, capture: :all_but_first))
    |> List.last()
    |> decimal_capture()
  end

  defp chapter_or_last_number(chapter_number, _text, _series_names), do: chapter_number

  defp remove_name(name, text) when is_binary(name) and name != "" do
    name
    |> Regex.escape()
    |> Regex.compile!("iu")
    |> Regex.replace(text, " ")
  end

  defp remove_name(_name, text), do: text

  defp captured_number(regex, text) do
    regex
    |> Regex.run(text, capture: :all_but_first)
    |> decimal_capture()
  end

  defp decimal_capture([number]), do: parse_decimal(number)
  defp decimal_capture(nil), do: nil

  defp parse_decimal(str) do
    case Decimal.parse(str) do
      {dec, ""} -> dec
      _ -> nil
    end
  end

  @doc ~S"""
  The metadata of an `info.txt` file: one `Key: Value` per line, with lists
  separated by commas.

  ## Examples

      iex> parse_info_text("Title: One Piece\nTags: action, pirates")
      %{title: "One Piece", tags: ["action", "pirates"]}

      iex> parse_info_text(nil)
      %{}

  """
  def parse_info_text(text) when is_binary(text) do
    text
    |> String.split(~r/\R/u)
    |> Enum.reduce(%{}, fn line, metadata ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          put_info_value(metadata, String.downcase(String.trim(key)), String.trim(value))

        _invalid_line ->
          metadata
      end
    end)
  end

  def parse_info_text(_text), do: %{}

  defp put_info_value(metadata, "gallery id", value) do
    case parse_metadata_id(value) do
      id when is_integer(id) -> Map.put(metadata, :id, id)
      nil -> metadata
    end
  end

  defp put_info_value(metadata, "title", value), do: put_info_text(metadata, :title, value)

  defp put_info_value(metadata, "alternative title", value),
    do: put_info_text(metadata, :alternative_title, value)

  defp put_info_value(metadata, "alternative_title", value),
    do: put_info_value(metadata, "alternative title", value)

  defp put_info_value(metadata, "artists", value), do: put_info_list(metadata, :artists, value)
  defp put_info_value(metadata, "groups", value), do: put_info_list(metadata, :groups, value)
  defp put_info_value(metadata, "types", value), do: put_info_list(metadata, :types, value)
  defp put_info_value(metadata, "series", value), do: put_info_list(metadata, :series, value)

  defp put_info_value(metadata, "characters", value),
    do: put_info_list(metadata, :characters, value)

  defp put_info_value(metadata, "tags", value), do: put_info_list(metadata, :tags, value)
  defp put_info_value(metadata, "language", value), do: put_info_list(metadata, :language, value)

  defp put_info_value(metadata, key, value)
       when key in ["chapter", "chapter number", "capítulo"] do
    case parse_chapter_number(value) do
      %Decimal{} = chapter_number -> Map.put(metadata, :chapter_number, chapter_number)
      nil -> metadata
    end
  end

  defp put_info_value(metadata, "finished", value) do
    case parse_metadata_boolean(value) do
      boolean when is_boolean(boolean) -> Map.put(metadata, :finished, boolean)
      nil -> metadata
    end
  end

  defp put_info_value(metadata, _key, _value), do: metadata

  defp put_info_text(metadata, key, value) do
    value
    |> usable_value?()
    |> put_usable_value(metadata, key, value)
  end

  defp put_usable_value(true = _usable?, metadata, key, value), do: Map.put(metadata, key, value)
  defp put_usable_value(false = _usable?, metadata, _key, _value), do: metadata

  defp put_info_list(metadata, key, value) do
    value
    |> list_values()
    |> put_list(metadata, key)
  end

  defp put_list([], metadata, _key), do: metadata
  defp put_list(values, metadata, key), do: Map.put(metadata, key, values)

  defp list_values(value) when is_binary(value) do
    value
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&usable_value?/1)
  end

  defp usable_value?(value) when is_binary(value) do
    value = String.trim(value)

    value != "" and String.downcase(value) != "n/a"
  end

  defp usable_value?(_value), do: false

  defp parse_metadata_id(value) when is_binary(value) do
    case Integer.parse(String.trim(value)) do
      {id, ""} when id > 0 -> id
      _invalid_id -> nil
    end
  end

  defp parse_metadata_boolean(value) when is_binary(value) do
    case value |> String.trim() |> String.downcase() do
      value when value in ["true", "yes", "y", "1", "finished", "complete", "completed"] ->
        true

      value when value in ["false", "no", "n", "0", "unfinished", "incomplete", "ongoing"] ->
        false

      _unknown ->
        nil
    end
  end

  @doc """
  Fills the blank `params` of a manga with `metadata`, as returned by
  `parse_folder_name/1`, `parse_info_text/1` and
  `Mangalixir.MangaImports.ComicInfo.parse/1`. Catalog values, such as
  artists and tags, are registered in the manga fields catalog.

  ## Examples

      iex> apply(%{title: "One Piece"}, %{"title" => ""})
      %{"title" => "One Piece"}

      iex> apply(%{title: "One Piece"}, %{"title" => "Typed by the admin"})
      %{"title" => "Typed by the admin"}

  """
  def apply(metadata, params) when map_size(metadata) == 0, do: params

  def apply(metadata, params) do
    params
    |> put_imported_id(metadata[:id])
    |> put_if_present_and_blank("title", metadata[:title])
    |> put_if_present_and_blank("alternative_title", metadata[:alternative_title])
    |> put_if_present_and_blank("description", metadata[:description])
    |> put_chapter_number_if_blank(metadata[:chapter_number])
    |> put_chapter_folder_title_if_blank(metadata[:chapter_folder_title])
    |> put_collection_if_blank("artists", catalog_values(metadata, :artists, "artist"))
    |> put_single_value_if_blank("circle", catalog_values(metadata, :groups, "circle"))
    |> put_single_value_if_blank("type", catalog_values(metadata, :types, "type"))
    |> put_collection_if_blank("series", Map.get(metadata, :series, []))
    |> put_collection_if_blank("characters", catalog_values(metadata, :characters, "character"))
    |> put_collection_if_blank("tags", catalog_values(metadata, :tags, "tag"))
    |> put_single_value_if_blank("language", catalog_values(metadata, :language, "language"))
    |> put_finished_if_blank(metadata[:finished])
  end

  @doc """
  Titles a manga after its folder when nothing else gave it a title. Official
  chapters get their default title from the original series instead.

  ## Examples

      iex> put_folder_title_if_blank(%{"title" => ""}, "One Piece")
      %{"title" => "One Piece"}

      iex> put_folder_title_if_blank(%{"title" => "", "chapter_number" => Decimal.new("5")}, "Chapter 5")
      %{"title" => "", "chapter_number" => Decimal.new("5")}

  """
  def put_folder_title_if_blank(%{"chapter_number" => %Decimal{}} = params, _folder_name),
    do: params

  def put_folder_title_if_blank(params, folder_name),
    do: put_if_present_and_blank(params, "title", folder_name)

  defp catalog_values(metadata, key, kind) do
    metadata
    |> Map.get(key, [])
    |> catalog_field_values(kind)
  end

  defp catalog_field_values(values, kind) do
    values
    |> Enum.reduce([], fn value, field_values ->
      case MangaFields.get_or_create_manga_field(%{kind: kind, name: value}) do
        {:ok, manga_field} -> [manga_field.name | field_values]
        {:error, _changeset} -> field_values
      end
    end)
    |> Enum.reverse()
    |> Enum.uniq()
  end

  defp put_imported_id(params, id) when is_integer(id) and id > 0, do: Map.put(params, :id, id)
  defp put_imported_id(params, _id), do: params

  defp put_if_present_and_blank(params, _key, value) when value in [nil, ""], do: params
  defp put_if_present_and_blank(params, key, value), do: put_if_blank(params, key, value)

  defp put_chapter_folder_title_if_blank(params, chapter_folder_title) do
    params
    |> Map.get("original_series_id")
    |> blank?()
    |> put_chapter_folder_title(params, chapter_folder_title)
  end

  defp put_chapter_folder_title(true = _no_original_series?, params, chapter_folder_title),
    do: put_if_present_and_blank(params, "title", chapter_folder_title)

  defp put_chapter_folder_title(false = _no_original_series?, params, _chapter_folder_title),
    do: params

  defp put_chapter_number_if_blank(params, chapter_number) do
    params
    |> Map.get("original_series_id")
    |> blank?()
    |> put_chapter_number(params, chapter_number)
  end

  defp put_chapter_number(true = _no_original_series?, params, _chapter_number), do: params

  defp put_chapter_number(false = _no_original_series?, params, chapter_number),
    do: put_if_present_and_blank(params, "chapter_number", chapter_number)

  defp put_collection_if_blank(params, _key, []), do: params
  defp put_collection_if_blank(params, key, values), do: put_if_blank(params, key, values)

  defp put_finished_if_blank(params, nil), do: params

  defp put_finished_if_blank(params, finished) when is_boolean(finished),
    do: put_if_blank(params, "finished", finished)

  defp put_single_value_if_blank(params, key, [value | _values]),
    do: put_if_blank(params, key, value)

  defp put_single_value_if_blank(params, _key, []), do: params

  defp put_if_blank(params, key, value) do
    params
    |> Map.get(key)
    |> blank?()
    |> put_when_blank(params, key, value)
  end

  defp put_when_blank(true = _blank?, params, key, value), do: Map.put(params, key, value)
  defp put_when_blank(false = _blank?, params, _key, _value), do: params

  @doc """
  True for nil, blank strings and lists of blank values.

  ## Examples

      iex> blank?("  ")
      true

      iex> blank?(["", nil])
      true

      iex> blank?("One Piece")
      false

  """
  def blank?(value) when value in [nil, ""], do: true
  def blank?(value) when is_binary(value), do: String.trim(value) == ""
  def blank?(value) when is_list(value), do: Enum.all?(value, &blank?/1)
  def blank?(_value), do: false
end
