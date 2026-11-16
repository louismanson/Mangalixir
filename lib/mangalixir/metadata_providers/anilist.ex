defmodule Mangalixir.MetadataProviders.AniList do
  @moduledoc """
  Original series metadata from the AniList GraphQL API: titles, synopsis,
  publishing status, the authors among the staff, and the cover. Every title
  and synonym becomes an alternative name of the series.
  """
  @behaviour Mangalixir.MetadataProviders.Provider

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP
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
  # The staff roles that make someone an author of the series.
  @author_role ~r/story|art|original|creator/i

  @impl true
  def name, do: "anilist"

  @impl true
  def label, do: "AniList"

  @impl true
  def kind, do: :series

  @impl true
  def search(%{title: title}) do
    case HTTP.post(@api_url, json: %{query: @query, variables: %{search: title}}) do
      {:ok, %{"data" => %{"Page" => %{"media" => media}}}} when is_list(media) ->
        {:ok, Enum.map(media, &candidate/1)}

      {:ok, _body} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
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
