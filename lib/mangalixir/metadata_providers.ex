defmodule Mangalixir.MetadataProviders do
  @moduledoc """
  Looks up the metadata of mangas and original series on external sites, as
  a media server does for its library:

    * mangas (doujinshi) on E-Hentai, then nhentai;
    * original series on AniList, then MangaDex, then Bangumi.

  The library scan asks for it in the background when a folder brings no
  `info.txt` or creates a series. A sure match is applied on its own and only
  fills the blank fields; otherwise the item waits for the admin to identify
  it, see `MangalixirWeb.MetadataIdentifyLive`.

  Each search ends in a `metadata_status`: `matched`, `unmatched`, or
  `unavailable` when no provider answered, which the app may retry later.
  """

  import Ecto.Query, warn: false

  alias Mangalixir.AppSettings
  alias Mangalixir.Jobs
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.MetadataProviders.AniList
  alias Mangalixir.MetadataProviders.Apply
  alias Mangalixir.MetadataProviders.Bangumi
  alias Mangalixir.MetadataProviders.EHentai
  alias Mangalixir.MetadataProviders.MangaDex
  alias Mangalixir.MetadataProviders.Match
  alias Mangalixir.MetadataProviders.Nhentai
  alias Mangalixir.Repo
  alias Mangalixir.Workers.FetchMetadataWorker

  @providers [EHentai, Nhentai, AniList, MangaDex, Bangumi]
  @topic "metadata"
  # How long an item without a match waits before "fetch pending" asks again.
  @recheck_after_seconds 24 * 60 * 60
  @retry_statuses ~w(pending unmatched unavailable)

  def subscribe, do: Phoenix.PubSub.subscribe(Mangalixir.PubSub, @topic)

  @doc "Every provider, in the order the app asks them."
  def all, do: @providers

  def get(name), do: Enum.find(@providers, &(&1.name() == name))

  @doc """
  The providers of `kind` (`:manga` or `:series`) the settings turn on.
  """
  def enabled(kind) do
    names = AppSettings.get_settings().metadata_providers
    Enum.filter(@providers, &(&1.kind() == kind and &1.name() in names))
  end

  @doc """
  What the providers search for a manga or a series: its title and artists.
  """
  def search_terms(%Manga{title: title, artists: artists}), do: %{title: title, artists: artists}

  def search_terms(%OriginalSeries{} = original_series) do
    %{
      title: original_series.display_title || String.replace(original_series.name, "_", " "),
      artists: OriginalSeries.artist_names(original_series)
    }
  end

  def kind(%Manga{}), do: :manga
  def kind(%OriginalSeries{}), do: :series

  @doc """
  The first sure match of the enabled providers of `kind`, in order:
  `{:ok, candidate}`, `:unmatched`, or `:unavailable` when none answered.
  """
  def find_match(kind, query) do
    kind
    |> enabled()
    |> find_match_in(query)
  end

  defp find_match_in([], _query), do: :unmatched

  defp find_match_in(providers, query) do
    Enum.reduce_while(providers, :unavailable, fn provider, result ->
      query
      |> provider.search()
      |> provider_match(query, result)
    end)
  end

  defp provider_match({:ok, candidates}, query, _result) do
    case Match.best_match(query, candidates) do
      {:ok, candidate} -> {:halt, {:ok, candidate}}
      :none -> {:cont, :unmatched}
    end
  end

  defp provider_match({:error, _reason}, _query, result), do: {:cont, result}

  ## Background fetch

  @doc """
  Enqueues the metadata search of a manga or series.
  """
  def enqueue_fetch(kind, id) when kind in [:manga, :series] do
    Jobs.enqueue(FetchMetadataWorker, [Atom.to_string(kind), id])
  end

  @doc """
  Enqueues the search of every manga and series still without metadata that
  wasn't looked up in the last day. Returns how many it enqueued.
  """
  def enqueue_pending_fetches do
    checked_before = DateTime.add(now(), -@recheck_after_seconds, :second)

    [{:manga, Manga}, {:series, OriginalSeries}]
    |> Enum.flat_map(fn {kind, schema} ->
      schema
      |> pending_query(checked_before)
      |> Repo.all()
      |> Enum.map(&{kind, &1})
    end)
    |> Enum.map(fn {kind, id} -> enqueue_fetch(kind, id) end)
    |> Enum.count(&match?({:ok, _jid}, &1))
  end

  defp pending_query(schema, checked_before) do
    from(item in schema,
      where: item.metadata_status in @retry_statuses,
      where: is_nil(item.metadata_checked_at) or item.metadata_checked_at < ^checked_before,
      select: item.id
    )
  end

  @doc """
  Looks up the metadata of a manga or series and applies a sure match.
  `FetchMetadataWorker` runs it.
  """
  def run_fetch(kind, id) do
    AppSettings.get_settings().metadata_fetch_enabled
    |> fetch_enabled(kind, id)
  end

  defp fetch_enabled(false = _enabled?, _kind, _id), do: :ok

  defp fetch_enabled(true = _enabled?, kind, id) do
    kind
    |> load(id)
    |> fetch_item()
  end

  defp load(:manga, id), do: Repo.get(Manga, id)
  defp load(:series, id), do: Repo.get(OriginalSeries, id)

  defp fetch_item(nil), do: :ok
  defp fetch_item(%{metadata_status: "matched"}), do: :ok
  defp fetch_item(%Manga{original_series_id: id}) when not is_nil(id), do: :ok

  defp fetch_item(item) do
    item
    |> kind()
    |> find_match(search_terms(item))
    |> fetch_result(item)
    |> tap(&broadcast/1)

    :ok
  end

  defp fetch_result({:ok, candidate}, item), do: Apply.apply_candidate(item, candidate)
  defp fetch_result(status, item), do: mark(item, Atom.to_string(status))

  defp mark(%Manga{} = manga, status),
    do: Mangas.update_manga_source(manga, %{metadata_status: status, metadata_checked_at: now()})

  defp mark(%OriginalSeries{} = original_series, status) do
    Mangas.update_original_series_metadata(original_series, %{
      metadata_status: status,
      metadata_checked_at: now()
    })
  end

  @doc """
  The mangas and series without a match, for the admin to identify.
  """
  def list_unidentified(limit \\ 20) do
    [{:manga, Manga, :title}, {:series, OriginalSeries, :display_title}]
    |> Enum.flat_map(fn {kind, schema, title_field} ->
      from(item in schema,
        where: item.metadata_status in ["unmatched", "unavailable"],
        order_by: [desc: item.metadata_checked_at, desc: item.id],
        limit: ^limit,
        select: %{
          id: item.id,
          title: field(item, ^title_field),
          status: item.metadata_status,
          checked_at: item.metadata_checked_at
        }
      )
      |> Repo.all()
      |> Enum.map(&Map.put(&1, :kind, kind))
    end)
    |> Enum.sort_by(& &1.checked_at, {:desc, DateTime})
    |> Enum.take(limit)
  end

  defp broadcast({:ok, item}) do
    Phoenix.PubSub.broadcast(Mangalixir.PubSub, @topic, {:metadata_fetched, kind(item), item.id})
  end

  defp broadcast(_error), do: :ok

  defp now, do: DateTime.utc_now(:second)
end
