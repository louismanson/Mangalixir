defmodule Mangalixir.MetadataProviders.Apply do
  @moduledoc """
  Applies a provider result to a manga or an original series. It only fills
  the blank fields: what came from the folder name, an `info.txt` or the admin
  always stays.

  The status of a series the library scan created is the exception: its
  `ongoing` is only the default, so the provider's status replaces it. The
  alternative names of a series add up: the provider's join the ones it has,
  each also without its punctuation.
  """

  alias Mangalixir.MangaImports.Metadata
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.CoverUploads
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP

  @manga_fields ~w(title alternative_title artists circle type series characters tags language)a

  @doc """
  Applies `candidate` to the manga or series.

  ## Examples

      iex> apply_candidate(manga, %Candidate{provider: "ehentai", id: "123", title: "One Piece 5"})
      {:ok, %Manga{metadata_status: "matched", metadata_provider: "ehentai"}}

  """
  def apply_candidate(%Manga{} = manga, %Candidate{} = candidate) do
    manga
    |> Map.take(@manga_fields)
    |> Map.new(fn {field, value} -> {Atom.to_string(field), value} end)
    |> then(&Metadata.apply(candidate.metadata, &1))
    |> then(&Mangas.update_manga(manga, &1))
    |> record_match(candidate)
  end

  def apply_candidate(
        %OriginalSeries{} = original_series,
        %Candidate{metadata: metadata} = candidate
      ) do
    %{}
    |> put_blank("description", original_series.description, metadata[:description])
    |> put_blank("author", original_series.author, metadata[:author])
    |> put_status(original_series, metadata[:status])
    |> put_alternative_names(original_series, metadata[:alternative_names])
    |> put_cover(original_series, metadata[:cover_url])
    |> then(&Mangas.update_original_series(original_series, &1))
    |> record_match(candidate)
  end

  defp record_match({:ok, %Manga{} = manga}, candidate),
    do: Mangas.update_manga_source(manga, match_attrs(candidate))

  defp record_match({:ok, %OriginalSeries{} = original_series}, candidate),
    do: Mangas.update_original_series_metadata(original_series, match_attrs(candidate))

  defp record_match({:error, changeset}, _candidate), do: {:error, changeset}

  defp match_attrs(candidate) do
    %{
      metadata_provider: candidate.provider,
      metadata_provider_id: candidate.id,
      metadata_status: "matched",
      metadata_checked_at: DateTime.utc_now(:second)
    }
  end

  defp put_blank(attrs, key, current, value) do
    {Metadata.blank?(current), Metadata.blank?(value)}
    |> put_when_blank(attrs, key, value)
  end

  defp put_when_blank({true, false}, attrs, key, value), do: Map.put(attrs, key, value)
  defp put_when_blank(_blanks, attrs, _key, _value), do: attrs

  defp put_status(attrs, %OriginalSeries{metadata_status: "pending"}, status)
       when is_binary(status),
       do: Map.put(attrs, "status", status)

  defp put_status(attrs, _original_series, _status), do: attrs

  defp put_alternative_names(attrs, %OriginalSeries{} = original_series, [_ | _] = names),
    do: Map.put(attrs, "alternative_names", original_series.alternative_names ++ names)

  defp put_alternative_names(attrs, _original_series, _names), do: attrs

  defp put_cover(attrs, original_series, url) do
    {Metadata.blank?(original_series.cover), Metadata.blank?(url)}
    |> download_cover(url, OriginalSeries.folder_path(original_series))
    |> put_downloaded_cover(attrs)
  end

  defp download_cover({true, false}, url, folder) do
    case HTTP.get(url, decode_body: false) do
      {:ok, image} when is_binary(image) and image != "" ->
        CoverUploads.store_binary!(image, url, folder)

      _not_downloaded ->
        nil
    end
  end

  defp download_cover(_blanks, _url, _folder), do: nil

  defp put_downloaded_cover(nil, attrs), do: attrs
  defp put_downloaded_cover(cover, attrs), do: Map.put(attrs, "cover", cover)
end
