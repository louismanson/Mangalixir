defmodule Mangalixir.MangaImports.EpubMetadata do
  @moduledoc """
  Reads the metadata of an EPUB into the shape
  `Mangalixir.MangaImports.Metadata.apply/2` takes:

    * its title, and its description as plain text;
    * its authors and illustrators are the artists;
    * its subjects are the tags;
    * its language, by its name when the code is known;
    * its number in its collection is the chapter number, else the volume its
      title names;
    * an EPUB of text is an ebook. It becomes a light novel only when AniList
      knows it as one, see `Mangalixir.MetadataProviders`.
  """

  alias Mangalixir.Library.Epub
  alias Mangalixir.MangaImports.Languages
  alias Mangalixir.MangaImports.Metadata

  @artist_roles [nil, "", "aut", "ill", "art", "cre"]
  @max_value_length 255

  @doc """
  The metadata of an open EPUB.

  ## Examples

      iex> parse(epub)
      %{
        title: "Overlord, Vol. 1",
        artists: ["Kugane Maruyama", "so-bin"],
        language: ["english"],
        chapter_number: Decimal.new("1"),
        types: ["ebook"]
      }

  """
  def parse(%Epub{layout: layout} = epub) do
    metadata = Epub.metadata(epub)

    %{}
    |> put_text(:title, metadata.title)
    |> put_text(:description, plain_text(metadata.description))
    |> put_list(:artists, artists(metadata.creators))
    |> put_list(:tags, metadata.subjects)
    |> put_list(:language, Languages.names(metadata.language))
    |> put_list(:types, types(layout))
    |> put_number(
      Metadata.parse_chapter_number(metadata.series_index) ||
        Metadata.parse_chapter_number(metadata.title)
    )
  end

  defp plain_text(html) do
    html
    |> String.replace(~r{<br\s*/?>}i, "\n")
    |> String.replace(~r{</(?:p|div|h[1-6]|li|blockquote)\s*>}i, "\n\n")
    |> LazyHTML.from_fragment()
    |> LazyHTML.text()
    |> String.replace(~r/[^\S\n]+/u, " ")
    |> String.replace(~r/ ?\n ?/, "\n")
    |> String.replace(~r/\n{3,}/, "\n\n")
    |> String.trim()
  end

  defp artists(creators) do
    creators
    |> Enum.filter(&(&1.role in @artist_roles))
    |> Enum.map(& &1.name)
  end

  defp types("ebook"), do: ["ebook"]
  defp types(_images), do: []

  defp put_text(metadata, key, value) do
    value
    |> Metadata.blank?()
    |> put_text(metadata, key, value)
  end

  defp put_text(true = _blank?, metadata, _key, _value), do: metadata
  defp put_text(false = _blank?, metadata, key, value), do: Map.put(metadata, key, value)

  defp put_list(metadata, key, values) do
    values
    |> Enum.reject(&(Metadata.blank?(&1) or String.length(&1) > @max_value_length))
    |> Enum.uniq()
    |> put_present_list(metadata, key)
  end

  defp put_present_list([], metadata, _key), do: metadata
  defp put_present_list(values, metadata, key), do: Map.put(metadata, key, values)

  defp put_number(metadata, nil), do: metadata
  defp put_number(metadata, number), do: Map.put(metadata, :chapter_number, number)
end
