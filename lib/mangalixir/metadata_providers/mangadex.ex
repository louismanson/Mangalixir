defmodule Mangalixir.MetadataProviders.MangaDex do
  @moduledoc """
  Original series metadata from the MangaDex API. MangaDex doesn't allow
  showing its covers from other sites, so the admin page shows none; the app
  downloads the cover when it applies the metadata.
  """
  @behaviour Mangalixir.MetadataProviders.Provider

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP
  alias Mangalixir.MetadataProviders.Text

  @search_url "https://api.mangadex.org/manga"
  @content_ratings ~w(safe suggestive erotica pornographic)
  @title_languages ~w(en ja-ro ja)
  # MangaDex lists a title in every language; the series keeps the ones a
  # parody would use.
  @alternative_name_languages ~w(en ja ja-ro)

  @impl true
  def name, do: "mangadex"

  @impl true
  def label, do: "MangaDex"

  @impl true
  def kind, do: :series

  @impl true
  def search(%{title: title}) do
    case HTTP.get(@search_url, params: params(title)) do
      {:ok, %{"data" => data}} when is_list(data) -> {:ok, Enum.map(data, &candidate/1)}
      {:ok, _body} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  defp params(title) do
    [
      {"title", title},
      {"limit", 5},
      {"order[relevance]", "desc"},
      {"includes[]", "author"},
      {"includes[]", "artist"},
      {"includes[]", "cover_art"}
    ] ++ Enum.map(@content_ratings, &{"contentRating[]", &1})
  end

  defp candidate(%{"id" => id} = manga) do
    attributes = Map.get(manga, "attributes", %{})
    relationships = Map.get(manga, "relationships", [])
    title = localized(attributes["title"]) || ""
    authors = relationship_names(relationships)
    cover = cover_url(id, relationships)

    %Candidate{
      provider: name(),
      id: id,
      url: "https://mangadex.org/title/#{id}",
      title: title,
      alternative_titles:
        attributes
        |> Map.get("altTitles", [])
        |> Enum.flat_map(&Map.values/1)
        |> Enum.reject(&(&1 == title)),
      artists: authors,
      cover_url: cover,
      year: attributes["year"],
      metadata: %{
        display_title: title,
        author: Text.join(authors),
        description: attributes["description"] |> localized() |> Text.plain(),
        status: status(attributes["status"]),
        cover_url: cover,
        alternative_names: alternative_names(title, attributes)
      }
    }
  end

  defp alternative_names(title, attributes) do
    attributes
    |> Map.get("altTitles", [])
    |> Enum.flat_map(&Map.to_list/1)
    |> Enum.filter(fn {language, _title} -> language in @alternative_name_languages end)
    |> Enum.map(fn {_language, alternative_title} -> alternative_title end)
    |> then(&Text.names([title | &1]))
  end

  defp localized(texts) when is_map(texts) and map_size(texts) > 0,
    do: Enum.find_value(@title_languages, &texts[&1]) || texts |> Map.values() |> hd()

  defp localized(_texts), do: nil

  defp relationship_names(relationships) do
    relationships
    |> Enum.filter(&(&1["type"] in ["author", "artist"]))
    |> Enum.map(&get_in(&1, ["attributes", "name"]))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp cover_url(id, relationships) do
    relationships
    |> Enum.find(&(&1["type"] == "cover_art"))
    |> cover_file()
    |> cover_file_url(id)
  end

  defp cover_file(%{"attributes" => %{"fileName" => file_name}}), do: file_name
  defp cover_file(_relationship), do: nil

  defp cover_file_url(nil, _id), do: nil
  defp cover_file_url(file_name, id), do: "https://uploads.mangadex.org/covers/#{id}/#{file_name}"

  defp status(status) when status in ["completed", "cancelled"], do: "finished"
  defp status(status) when status in ["ongoing", "hiatus"], do: "ongoing"
  defp status(_status), do: nil
end
