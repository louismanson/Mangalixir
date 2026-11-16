defmodule MangalixirWeb.MetadataIdentifyLive do
  @moduledoc """
  The admin page that identifies a manga or an original series: it searches
  one metadata provider and applies the result the admin picks. Applying only
  fills the blank fields, as the automatic lookup does.
  """
  use MangalixirWeb, :live_view

  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.MetadataProviders
  alias Mangalixir.MetadataProviders.Apply
  alias MangalixirWeb.PageHTML

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    item = load(socket.assigns.live_action, id)
    kind = MetadataProviders.kind(item)
    providers = Enum.filter(MetadataProviders.all(), &(&1.kind() == kind))
    query = MetadataProviders.search_terms(item)

    socket
    |> assign(:page_title, gettext("Identify"))
    |> assign(:item, item)
    |> assign(:kind, kind)
    |> assign(:providers, providers)
    |> assign(:candidates, %{})
    |> assign(:searched?, false)
    |> assign(:searching?, false)
    |> assign(:search_error, nil)
    |> assign(:form, search_form(query, default_provider(kind, providers)))
    |> stream_configure(:results, dom_id: &"identify-result-#{&1.key}")
    |> stream(:results, [])
    |> then(&{:ok, &1})
  end

  defp load(:manga, id), do: Mangas.get_manga!(id)
  defp load(:series, id), do: Mangas.get_original_series!(id)

  defp default_provider(kind, providers) do
    kind
    |> MetadataProviders.enabled()
    |> Kernel.++(providers)
    |> hd()
    |> then(& &1.name())
  end

  defp search_form(query, provider_name) do
    to_form(
      %{
        "title" => query.title,
        "artists" => Enum.map_join(query.artists, ", ", &String.replace(&1, "_", " ")),
        "provider" => provider_name
      },
      as: :identify
    )
  end

  @impl true
  def handle_event("search", %{"identify" => params}, socket) do
    socket.assigns.providers
    |> Enum.find(&(&1.name() == params["provider"]))
    |> start_search(params, assign(socket, :form, to_form(params, as: :identify)))
    |> then(&{:noreply, &1})
  end

  def handle_event("apply", %{"key" => key}, socket) do
    socket.assigns.candidates
    |> Map.get(key)
    |> apply_candidate(socket)
    |> then(&{:noreply, &1})
  end

  defp start_search(nil, _params, socket), do: socket

  defp start_search(provider, params, socket) do
    query = %{
      title: String.trim(params["title"] || ""),
      artists: split_artists(params["artists"])
    }

    socket
    |> assign(:search_error, nil)
    |> assign(:searched?, true)
    |> assign(:searching?, true)
    |> start_async(:search, fn -> provider.search(query) end)
  end

  defp split_artists(text) do
    (text || "")
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  @impl true
  def handle_async(:search, {:ok, {:ok, candidates}}, socket) do
    keyed = candidates |> Enum.with_index() |> Enum.map(&keyed_candidate/1)

    socket
    |> assign(:searching?, false)
    |> assign(:candidates, Map.new(keyed, &{&1.key, &1.candidate}))
    |> stream(:results, keyed, reset: true)
    |> then(&{:noreply, &1})
  end

  def handle_async(:search, {:ok, {:error, :unavailable}}, socket),
    do: {:noreply, search_failed(socket, :unavailable)}

  def handle_async(:search, _failed, socket), do: {:noreply, search_failed(socket, :failed)}

  defp keyed_candidate({candidate, index}),
    do: %{key: "#{candidate.provider}-#{index}", candidate: candidate}

  defp search_failed(socket, reason) do
    socket
    |> assign(:searching?, false)
    |> assign(:search_error, reason)
    |> assign(:candidates, %{})
    |> stream(:results, [], reset: true)
  end

  defp apply_candidate(nil, socket), do: socket

  defp apply_candidate(candidate, socket) do
    case Apply.apply_candidate(socket.assigns.item, candidate) do
      {:ok, item} ->
        socket
        |> put_flash(
          :info,
          gettext("Metadata from %{provider} applied.",
            provider: provider_label(candidate.provider)
          )
        )
        |> push_navigate(to: edit_path(item))

      {:error, _changeset} ->
        put_flash(socket, :error, gettext("The metadata could not be applied."))
    end
  end

  @doc """
  The edit page of the manga or series.

  ## Examples

      iex> edit_path(%Manga{id: 12})
      "/admin/mangas/12/edit"

  """
  def edit_path(%Manga{id: id}), do: ~p"/admin/mangas/#{id}/edit"
  def edit_path(%OriginalSeries{id: id}), do: ~p"/admin/original-series/#{id}/edit"

  @doc """
  The title of the manga or series.

  ## Examples

      iex> item_title(%Manga{title: "One Shot"})
      "One Shot"

      iex> item_title(%OriginalSeries{name: "one_piece"})
      "One Piece"

  """
  def item_title(%Manga{title: title}), do: title

  def item_title(%OriginalSeries{} = original_series),
    do: PageHTML.original_series_title(original_series)

  @doc """
  What the manga or series already has, as `{label, value}`.

  ## Examples

      iex> item_details(%Manga{artists: ["oda"], tags: ["a", "b"], characters: [], language: "english"})
      [{"Artists", "oda"}, {"Tags", 2}, {"Characters", 0}, {"Language", "english"}]

  """
  def item_details(%Manga{} = manga) do
    [
      {gettext("Artists"), Enum.join(manga.artists, ", ")},
      {gettext("Tags"), length(manga.tags)},
      {gettext("Characters"), length(manga.characters)},
      {gettext("Language"), manga.language}
    ]
  end

  def item_details(%OriginalSeries{} = original_series) do
    [
      {gettext("Author"), original_series.author},
      {gettext("Status"), PageHTML.original_series_status_label(original_series.status)},
      {gettext("Description"), description_state(original_series.description)}
    ]
  end

  defp description_state(description) when description in [nil, ""], do: nil
  defp description_state(_description), do: gettext("Yes")

  @doc """
  The `{label, name}` options of the provider select.

  ## Examples

      iex> provider_options([MangaDex])
      [{"MangaDex", "mangadex"}]

  """
  def provider_options(providers), do: Enum.map(providers, &{&1.label(), &1.name()})

  @doc """
  The label of a provider, or its name when it is unknown.

  ## Examples

      iex> provider_label("ehentai")
      "E-Hentai"

      iex> provider_label("upload")
      "upload"

  """
  def provider_label(name) do
    case MetadataProviders.get(name) do
      nil -> name
      provider -> provider.label()
    end
  end

  @doc """
  The label of a metadata status.

  ## Examples

      iex> metadata_status_label("matched")
      "Identified"

      iex> metadata_status_label(nil)
      nil

  """
  def metadata_status_label(nil), do: nil
  def metadata_status_label("pending"), do: gettext("Waiting for the lookup")
  def metadata_status_label("matched"), do: gettext("Identified")
  def metadata_status_label("unmatched"), do: gettext("No sure match")
  def metadata_status_label("unavailable"), do: gettext("Providers unavailable")

  @doc """
  The badge classes of a metadata status.

  ## Examples

      iex> metadata_status_class("unmatched")
      "bg-warning/12 text-warning"

  """
  def metadata_status_class("matched"), do: "bg-success/12 text-success"
  def metadata_status_class("unmatched"), do: "bg-warning/12 text-warning"
  def metadata_status_class("unavailable"), do: "bg-danger/12 text-danger"
  def metadata_status_class(_status), do: "bg-accent/12 text-accent"

  @doc """
  The other names of a result: for a series, the alternative names that
  applying it adds.

  ## Examples

      iex> candidate_alternative_names(%Candidate{title: "One Piece", metadata: %{alternative_names: ["One Piece", "ワンピース"]}})
      ["ワンピース"]

  """
  def candidate_alternative_names(%{metadata: %{alternative_names: names}, title: title}),
    do: Enum.reject(names, &(&1 == title))

  def candidate_alternative_names(%{alternative_titles: titles}), do: titles

  @doc """
  The artists, pages and year of a result, the ones it has.

  ## Examples

      iex> candidate_facts(%Candidate{artists: ["Oda"], pages: 24, year: nil})
      ["Oda", "24 pages"]

  """
  def candidate_facts(candidate) do
    [
      Enum.join(candidate.artists, ", "),
      candidate.pages && gettext("%{count} pages", count: candidate.pages),
      candidate.year
    ]
    |> Enum.reject(&(&1 in [nil, ""]))
  end
end
