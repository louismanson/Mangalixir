defmodule Mangalixir.MetadataProviders.AniList do
  @moduledoc """
  Original series metadata from the AniList GraphQL API: titles, synopsis,
  publishing status, the authors among the staff, and the cover. Every title
  and synonym becomes an alternative name of the series. It also tells the
  ebooks that are light novels apart, see `light_novel?/1`.
  """
  @behaviour Mangalixir.MetadataProviders.Provider

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP
  alias Mangalixir.MetadataProviders.Match
  alias Mangalixir.MetadataProviders.Text

  @api_url "https://graphql.anilist.co"
  @query """
  query ($search: String) {
    Page(perPage: 5) {
      media(search: $search, type: MANGA, sort: SEARCH_MATCH) {
        id
        siteUrl
        title { romaji english native }
        synonyms
        description(asHtml: false)
        status
        startDate { year }
        coverImage { extraLarge large }
        staff(perPage: 8, sort: RELEVANCE) { edges { role node { name { full } } } }
      }
    }
  }
  """
  @novel_query """
  query ($search: String) {
    Page(perPage: 10) {
      media(search: $search, type: MANGA, format: NOVEL) { title { romaji english } synonyms }
    }
  }
  """
  @author_role ~r/story|art|original|creator/i
  @volume ~r/\s+(?:vol|volume|volumen|tomo|book|libro|v)?\s*\d.*$/u

  @impl true
  def name, do: "anilist"

  @impl true
  def label, do: "AniList"

  @impl true
  def kind, do: :series

  @impl true
  def search(%{title: title}) do
    with {:ok, media} <- media(@query, title), do: {:ok, Enum.map(media, &candidate/1)}
  end

  @doc """
  True when AniList has a light novel named like the ebook `title`, out of
  its volume: one of its titles is the same, or starts with it, as
  "Mushoku Tensei: Jobless Reincarnation" for "Mushoku Tensei - Volumen 01".
  Returns `{:error, reason}` when AniList doesn't answer.

  ## Examples

      iex> light_novel?("Overlord, Vol. 1")
      {:ok, true}

      iex> light_novel?("The Dark Tower")
      {:ok, false}

  """
  def light_novel?(title) do
    series = title |> Match.normalize() |> String.replace(@volume, "")

    with {:ok, media} <- media(@novel_query, series),
         do: {:ok, series != "" and Enum.any?(media, &novel_named?(&1, series))}
  end

  defp media(query, search) do
    case HTTP.post(@api_url, json: %{query: query, variables: %{search: search}}) do
      {:ok, %{"data" => %{"Page" => %{"media" => media}}}} when is_list(media) -> {:ok, media}
      {:ok, _body} -> {:ok, []}
      error -> error
    end
  end

  defp novel_named?(media, series) do
    [media["title"]["romaji"], media["title"]["english"] | media["synonyms"] || []]
    |> Enum.map(&Match.normalize/1)
    |> Enum.any?(&(&1 == series or String.starts_with?(&1, series <> " ")))
  end

  defp candidate(media) do
    titles = Map.get(media, "title", %{})
    title = titles["english"] || titles["romaji"] || titles["native"] || ""
    authors = authors(media)
    cover = get_in(media, ["coverImage", "extraLarge"]) || get_in(media, ["coverImage", "large"])

    alternative_names =
      Text.names([
        titles["english"],
        titles["romaji"],
        titles["native"] | Map.get(media, "synonyms") || []
      ])

    %Candidate{
      provider: name(),
      id: to_string(media["id"]),
      url: media["siteUrl"],
      title: title,
      alternative_titles:
        [titles["romaji"], titles["native"] | Map.get(media, "synonyms", [])]
        |> Enum.reject(&(&1 in [nil, "", title])),
      artists: authors,
      cover_url: cover,
      thumbnail_url: cover,
      year: get_in(media, ["startDate", "year"]),
      metadata: %{
        display_title: title,
        author: Text.join(authors),
        description: Text.plain(media["description"]),
        status: status(media["status"]),
        cover_url: cover,
        alternative_names: alternative_names
      }
    }
  end

  defp authors(media) do
    media
    |> get_in(["staff", "edges"])
    |> List.wrap()
    |> Enum.filter(&Regex.match?(@author_role, &1["role"] || ""))
    |> Enum.map(&get_in(&1, ["node", "name", "full"]))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp status(status) when status in ["FINISHED", "CANCELLED"], do: "finished"
  defp status(status) when status in ["RELEASING", "HIATUS", "NOT_YET_RELEASED"], do: "ongoing"
  defp status(_status), do: nil
end
