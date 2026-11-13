defmodule Mangalixir.MetadataProviders.EHentai do
  @moduledoc """
  Gallery metadata from E-Hentai: the search page gives the galleries and
  the `gdata` API their titles, category and namespaced tags.

  The tags keep the namespaces the app already uses, such as `female:glasses`;
  `artist:`, `group:`, `parody:`, `character:` and `language:` fill the
  fields of the same meaning.
  """
  @behaviour Mangalixir.MetadataProviders.Provider

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP
  alias Mangalixir.MetadataProviders.Match

  @search_url "https://e-hentai.org/"
  @api_url "https://api.e-hentai.org/api.php"
  @gallery_link ~r"https://e-hentai\.org/g/(\d+)/([0-9a-f]{10})/"
  @results 5
  @tag_namespaces ~w(female male mixed other)
  # Language tags that say how a gallery was made, not its language.
  @not_languages ["translated", "rewrite", "speechless", "text cleaned"]
  # The API escapes the titles as HTML.
  @entities [{"&amp;", "&"}, {"&quot;", "\""}, {"&#039;", "'"}, {"&lt;", "<"}, {"&gt;", ">"}]

  @impl true
  def name, do: "ehentai"

  @impl true
  def label, do: "E-Hentai"

  @impl true
  def kind, do: :manga

  @impl true
  def search(%{title: title} = query) do
    query
    |> Map.get(:artists, [])
    |> search_text(title)
    |> galleries()
    |> retry_without_artists(query)
    |> gallery_metadata()
  end

  defp search_text([artist | _rest], title), do: ~s(#{title} artist:"#{artist_words(artist)}$")
  defp search_text([], title), do: title

  defp artist_words(artist), do: String.replace(artist, "_", " ")

  # Searching with the artist is more precise, but sites name artists in
  # their own ways, so an empty result is retried with the title alone.
  defp retry_without_artists({:ok, []}, %{title: title, artists: [_ | _]}),
    do: galleries(title)

  defp retry_without_artists(result, _query), do: result

  defp galleries(text) do
    case HTTP.get(@search_url, params: [f_search: text]) do
      {:ok, html} when is_binary(html) -> {:ok, gallery_links(html)}
      {:ok, _body} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  defp gallery_links(html) do
    @gallery_link
    |> Regex.scan(html, capture: :all_but_first)
    |> Enum.uniq()
    |> Enum.take(@results)
    |> Enum.map(fn [gid, token] -> [String.to_integer(gid), token] end)
  end

  defp gallery_metadata({:ok, []}), do: {:ok, []}

  defp gallery_metadata({:ok, gidlist}) do
    case HTTP.post(@api_url, json: %{method: "gdata", gidlist: gidlist, namespace: 1}) do
      {:ok, body} -> {:ok, body |> decode() |> Map.get("gmetadata", []) |> candidates()}
      {:error, reason} -> {:error, reason}
    end
  end

  defp gallery_metadata({:error, reason}), do: {:error, reason}

  defp decode(body) when is_map(body), do: body

  defp decode(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} when is_map(decoded) -> decoded
      _invalid -> %{}
    end
  end

  defp candidates(galleries) do
    galleries
    |> Enum.reject(&Map.has_key?(&1, "error"))
    |> Enum.map(&candidate/1)
  end

  defp candidate(gallery) do
    tags = gallery |> Map.get("tags", []) |> Enum.map(&split_tag/1)
    title = unescape(gallery["title"])
    japanese_title = gallery["title_jpn"] |> unescape() |> blank_to_nil()

    %Candidate{
      provider: name(),
      id: "#{gallery["gid"]}/#{gallery["token"]}",
      url: "https://e-hentai.org/g/#{gallery["gid"]}/#{gallery["token"]}/",
      title: title,
      alternative_titles: List.wrap(japanese_title),
      artists: tag_values(tags, "artist"),
      tags: content_tags(tags),
      cover_url: gallery["thumb"],
      thumbnail_url: gallery["thumb"],
      pages: integer(gallery["filecount"]),
      year: posted_year(gallery["posted"]),
      metadata: %{
        title: Match.clean_title(title),
        alternative_title: Match.clean_title(japanese_title),
        artists: tag_values(tags, "artist"),
        groups: tag_values(tags, "group"),
        series: tag_values(tags, "parody"),
        characters: tag_values(tags, "character"),
        language: tags |> tag_values("language") |> Enum.reject(&(&1 in @not_languages)),
        tags: content_tags(tags),
        types: gallery |> Map.get("category") |> List.wrap()
      }
    }
  end

  defp split_tag(tag) do
    case String.split(tag, ":", parts: 2) do
      [namespace, value] -> {namespace, value}
      [value] -> {"other", value}
    end
  end

  defp tag_values(tags, namespace),
    do: for({^namespace, value} <- tags, do: value)

  defp content_tags(tags),
    do: for({namespace, value} <- tags, namespace in @tag_namespaces, do: "#{namespace}:#{value}")

  defp integer(value) when is_integer(value), do: value

  defp integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {integer, ""} -> integer
      _invalid -> nil
    end
  end

  defp integer(_value), do: nil

  defp posted_year(posted) do
    posted
    |> integer()
    |> unix_year()
  end

  defp unix_year(nil), do: nil
  defp unix_year(seconds), do: DateTime.from_unix!(seconds).year

  defp unescape(nil), do: nil

  defp unescape(text),
    do:
      Enum.reduce(@entities, text, fn {entity, char}, text ->
        String.replace(text, entity, char)
      end)

  defp blank_to_nil(value) when value in [nil, ""], do: nil
  defp blank_to_nil(value), do: value
end
