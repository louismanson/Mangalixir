defmodule Mangalixir.MetadataProviders.Nhentai do
  @moduledoc """
  Gallery metadata from the nhentai API. nhentai often answers automated
  clients with a bot check; the app then takes it as unavailable.
  """
  @behaviour Mangalixir.MetadataProviders.Provider

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP
  alias Mangalixir.MetadataProviders.Match

  @search_url "https://nhentai.net/api/galleries/search"
  @results 5
  @image_types %{"j" => "jpg", "p" => "png", "g" => "gif", "w" => "webp"}

  @impl true
  def name, do: "nhentai"

  @impl true
  def label, do: "nhentai"

  @impl true
  def kind, do: :manga

  @impl true
  def search(%{title: title} = query) do
    query
    |> Map.get(:artists, [])
    |> search_text(title)
    |> galleries()
    |> retry_without_artists(query)
  end

  defp search_text([artist | _rest], title),
    do: ~s(#{title} artist:"#{String.replace(artist, "_", " ")}")

  defp search_text([], title), do: title

  # Searching with the artist is more precise, but sites name artists in
  # their own ways, so an empty result is retried with the title alone.
  defp retry_without_artists({:ok, []}, %{title: title, artists: [_ | _]}),
    do: galleries(title)

  defp retry_without_artists(result, _query), do: result

  defp galleries(text) do
    case HTTP.get(@search_url, params: [query: text, page: 1]) do
      {:ok, %{"result" => galleries}} when is_list(galleries) ->
        {:ok, galleries |> Enum.take(@results) |> Enum.map(&candidate/1)}

      {:ok, _body} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp candidate(gallery) do
    titles = Map.get(gallery, "title", %{})
    tags = gallery |> Map.get("tags", []) |> Enum.map(&{&1["type"], &1["name"]})
    title = titles["english"] || titles["pretty"] || ""
    cover = cover_url(gallery)

    %Candidate{
      provider: name(),
      id: to_string(gallery["id"]),
      url: "https://nhentai.net/g/#{gallery["id"]}/",
      title: title,
      alternative_titles: Enum.reject([titles["japanese"], titles["pretty"]], &is_nil/1),
      artists: tag_values(tags, "artist"),
      tags: tag_values(tags, "tag"),
      cover_url: cover,
      thumbnail_url: cover,
      pages: gallery["num_pages"],
      year: upload_year(gallery["upload_date"]),
      metadata: %{
        title: Match.clean_title(title),
        alternative_title: Match.clean_title(titles["japanese"]),
        artists: tag_values(tags, "artist"),
        groups: tag_values(tags, "group"),
        series: tag_values(tags, "parody"),
        characters: tag_values(tags, "character"),
        language: tags |> tag_values("language") |> Enum.reject(&(&1 == "translated")),
        tags: tag_values(tags, "tag"),
        types: tag_values(tags, "category")
      }
    }
  end

  defp tag_values(tags, type), do: for({^type, value} <- tags, do: value)

  defp cover_url(%{"media_id" => media_id, "images" => %{"cover" => %{"t" => type}}}),
    do: "https://t.nhentai.net/galleries/#{media_id}/cover.#{Map.get(@image_types, type, "jpg")}"

  defp cover_url(_gallery), do: nil

  defp upload_year(seconds) when is_integer(seconds), do: DateTime.from_unix!(seconds).year
  defp upload_year(_seconds), do: nil
end
