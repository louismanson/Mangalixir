defmodule Mangalixir.MangaImports.ComicInfo do
  @moduledoc """
  Reads the `ComicInfo.xml` of a CBZ, the metadata file comic readers and
  downloaders put in their archives, into the metadata that
  `Mangalixir.MangaImports.Metadata.apply/2` takes:

    * `Title` is the title and `Number` the chapter number;
    * `Writer`, `Penciller`, `Inker` and `CoverArtist` are the artists;
    * `Teams` are the circles;
    * `Genre` and `Tags` are the tags;
    * `Characters` are the characters;
    * `LanguageISO` is the language, by its name when the code is known;
    * `Summary` is the description.

  ComicInfo is a flat list of elements, so a few regular expressions read it
  without an XML parser.
  """

  alias Mangalixir.MangaImports.Metadata

  @languages %{
    "ar" => "arabic",
    "de" => "german",
    "en" => "english",
    "es" => "spanish",
    "fr" => "french",
    "id" => "indonesian",
    "it" => "italian",
    "ja" => "japanese",
    "ko" => "korean",
    "nl" => "dutch",
    "pl" => "polish",
    "pt" => "portuguese",
    "pt-br" => "brazilian portuguese",
    "ru" => "russian",
    "th" => "thai",
    "tr" => "turkish",
    "uk" => "ukrainian",
    "vi" => "vietnamese",
    "zh" => "chinese"
  }

  @artist_elements ~w(Writer Penciller Inker CoverArtist)
  @tag_elements ~w(Genre Tags)

  @doc """
  The metadata in the text of a `ComicInfo.xml`.

  ## Examples

      iex> parse("<ComicInfo><Title>Naruto</Title><Number>5</Number></ComicInfo>")
      %{title: "Naruto", chapter_number: Decimal.new("5")}

      iex> parse(nil)
      %{}

  """
  def parse(xml) when is_binary(xml) do
    %{}
    |> put_text(:title, element(xml, "Title"))
    |> put_text(:description, element(xml, "Summary"))
    |> put_chapter_number(element(xml, "Number"))
    |> put_list(:artists, Enum.flat_map(@artist_elements, &list(xml, &1)))
    |> put_list(:groups, list(xml, "Teams"))
    |> put_list(:tags, Enum.flat_map(@tag_elements, &list(xml, &1)))
    |> put_list(:characters, list(xml, "Characters"))
    |> put_list(:language, xml |> element("LanguageISO") |> language())
  end

  def parse(_xml), do: %{}

  defp element(xml, name) do
    ~r{<#{name}(?:\s[^>]*)?>(.*?)</#{name}\s*>}s
    |> Regex.run(xml, capture: :all_but_first)
    |> element_text()
  end

  defp element_text([text]), do: text |> strip_cdata() |> unescape() |> String.trim()
  defp element_text(nil), do: ""

  defp strip_cdata(text), do: Regex.replace(~r/<!\[CDATA\[(.*?)\]\]>/s, text, "\\1")

  defp unescape(text) do
    ~r/&(#x[0-9a-fA-F]+|#\d+|lt|gt|quot|apos|amp);/
    |> Regex.replace(text, fn _entity, name -> entity(name) end)
  end

  defp entity("lt"), do: "<"
  defp entity("gt"), do: ">"
  defp entity("quot"), do: "\""
  defp entity("apos"), do: "'"
  defp entity("amp"), do: "&"
  defp entity("#x" <> hex), do: codepoint(Integer.parse(hex, 16))
  defp entity("#" <> decimal), do: codepoint(Integer.parse(decimal))

  defp codepoint({codepoint, ""}) when codepoint in 0..0x10FFFF, do: <<codepoint::utf8>>
  defp codepoint(_invalid), do: ""

  defp list(xml, name) do
    xml
    |> element(name)
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&blank?/1)
  end

  defp blank?(value), do: Metadata.blank?(value) or String.downcase(value) == "n/a"

  defp language(""), do: []

  defp language(code) do
    code
    |> String.downcase()
    |> then(&Map.get(@languages, &1, &1))
    |> List.wrap()
  end

  defp put_text(metadata, key, value) do
    value
    |> blank?()
    |> put_text(metadata, key, value)
  end

  defp put_text(true = _blank?, metadata, _key, _value), do: metadata
  defp put_text(false = _blank?, metadata, key, value), do: Map.put(metadata, key, value)

  defp put_chapter_number(metadata, number) do
    case Metadata.parse_chapter_number(number) do
      %Decimal{} = chapter_number -> Map.put(metadata, :chapter_number, chapter_number)
      nil -> metadata
    end
  end

  defp put_list(metadata, _key, []), do: metadata
  defp put_list(metadata, key, values), do: Map.put(metadata, key, Enum.uniq(values))
end
