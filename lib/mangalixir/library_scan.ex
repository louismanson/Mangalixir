defmodule Mangalixir.LibraryScan do
  @moduledoc """
  Keeps the database in step with the manga folders the admin drops in the
  library:

    * a new folder becomes a manga;
    * a folder whose pages changed gets its new pages;
    * a folder that was moved or renamed keeps its manga;
    * the manga of a folder that is gone is deleted.

  A folder with pages is a manga, and so is a CBZ, ZIP, PDF or EPUB file, see
  `Mangalixir.Library.Archive`. A folder whose subfolders or archives hold pages
  is an original series, as each folder of `series/`: they are its chapters,
  numbered after their names, its EPUBs of text are its novels, and an image next
  to them is its cover. The metadata comes from the names and from `info.txt`,
  the `ComicInfo.xml` of a CBZ or the package of an EPUB.

  The scan runs on Exq: `LibraryScanWorker` reconciles the library and enqueues
  one `ImportFolderWorker` per new folder. The progress is broadcast on the
  `"library_scan"` PubSub topic as `{:library_scan, %Scan{}}`. A folder whose
  import crashes counts as failed until the next scan tries it again.
  """

  import Ecto.Query, warn: false

  require Logger

  alias Mangalixir.Jobs
  alias Mangalixir.Library
  alias Mangalixir.Library.Archive
  alias Mangalixir.Library.Cache
  alias Mangalixir.LibraryScan.Scan
  alias Mangalixir.MangaImports
  alias Mangalixir.MangaImports.ComicInfo
  alias Mangalixir.MangaImports.EpubMetadata
  alias Mangalixir.MangaImports.Metadata
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.MetadataProviders
  alias Mangalixir.Repo
  alias Mangalixir.Workers.ImportFolderWorker
  alias Mangalixir.Workers.LibraryScanWorker

  @topic "library_scan"
  @max_depth 6
  @stale_after_seconds 60 * 60
  @upload_source ~r{\Amangas/\d+(?:\.epub)?\z}
  @sections Library.sections()

  @doc """
  Subscribes the caller to the progress of the scans.

  ## Examples

      iex> subscribe()
      :ok

  """
  def subscribe, do: Phoenix.PubSub.subscribe(Mangalixir.PubSub, @topic)

  @doc """
  Starts a scan, unless one is already running.

  ## Examples

      iex> start_scan()
      {:ok, %Scan{status: "running"}}

      iex> start_scan()
      {:error, :already_running}

  """
  def start_scan do
    expire_stale_scans()

    %Scan{}
    |> Scan.changeset(%{status: "running", started_at: now()})
    |> Repo.insert()
    |> enqueue_scan()
  end

  defp enqueue_scan({:ok, scan}) do
    broadcast(scan)

    case Jobs.enqueue(LibraryScanWorker, [scan.id]) do
      {:ok, _jid} -> {:ok, Repo.get!(Scan, scan.id)}
      {:error, reason} -> fail_scan(scan, reason)
    end
  end

  defp enqueue_scan({:error, _changeset}), do: {:error, :already_running}

  defp fail_scan(scan, reason) do
    scan
    |> finish("failed", %{errors: [issue("", "could not enqueue the scan: #{inspect(reason)}")]})
    |> then(&{:error, {:enqueue_failed, &1}})
  end

  @doc """
  Marks failed the running scans with no progress for an hour, so they stop
  blocking new ones. Returns how many it marked.

  ## Examples

      iex> expire_stale_scans()
      1

  """
  def expire_stale_scans do
    stale_before = DateTime.add(now(), -@stale_after_seconds, :second)
    issues = [issue("", "the scan stopped making progress and was given up")]

    {count, scans} =
      Scan
      |> where([scan], scan.status == "running" and scan.updated_at < ^stale_before)
      |> select([scan], scan)
      |> update([scan],
        set: [
          status: "failed",
          finished_at: ^now(),
          updated_at: ^now(),
          errors: fragment("? || ?", scan.errors, type(^issues, {:array, :map}))
        ]
      )
      |> Repo.update_all([])

    Enum.each(scans, &broadcast/1)
    count
  end

  @doc """
  The last scan started, or nil.

  ## Examples

      iex> get_latest_scan()
      %Scan{}

  """
  def get_latest_scan do
    Scan
    |> order_by([scan], desc: scan.started_at, desc: scan.id)
    |> limit(1)
    |> Repo.one()
  end

  @doc """
  The last `limit` scans, newest first.

  ## Examples

      iex> list_recent_scans(2)
      [%Scan{}, %Scan{}]

  """
  def list_recent_scans(limit \\ 10) do
    Scan
    |> order_by([scan], desc: scan.started_at, desc: scan.id)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  True when the periodic scan is due: no scan ran in the last `minutes`.

  ## Examples

      iex> due?(60)
      true

  """
  def due?(minutes) when is_integer(minutes) do
    get_latest_scan()
    |> scan_due?(DateTime.add(now(), -minutes * 60, :second))
  end

  defp scan_due?(nil, _due_before), do: true
  defp scan_due?(%Scan{status: "running"}, _due_before), do: false

  defp scan_due?(%Scan{started_at: started_at}, due_before),
    do: DateTime.compare(started_at, due_before) != :gt

  @doc """
  Reconciles the library with the database and enqueues the import of each
  new folder. `LibraryScanWorker` runs it.

  An empty library while the database has mangas is most likely a volume
  that is not mounted, so the scan aborts instead of deleting every manga.

  ## Examples

      iex> run_scan(scan.id)
      :ok

  """
  def run_scan(scan_id) do
    case Repo.get(Scan, scan_id) do
      %Scan{status: "running"} = scan -> scan_library_or_fail(scan)
      _finished_or_missing -> :ok
    end
  end

  defp scan_library_or_fail(scan) do
    scan_library(scan, Library.root())
  rescue
    exception ->
      log_crash("the library scan #{scan.id}", exception, __STACKTRACE__)
      crash_scan(scan.id, "the scan crashed: #{Exception.message(exception)}")
  end

  defp crash_scan(scan_id, message) do
    append_issues(scan_id, :errors, [issue("", message)])

    scan_id
    |> scan_query()
    |> where([scan], scan.status == "running")
    |> Repo.update_all(set: [status: "failed", finished_at: now(), updated_at: now()])

    Scan
    |> Repo.get(scan_id)
    |> broadcast()

    :ok
  end

  defp log_crash(subject, exception, stacktrace),
    do: Logger.error("#{subject} crashed:\n" <> Exception.format(:error, exception, stacktrace))

  defp scan_library(scan, root) do
    case File.dir?(root) do
      true -> scan |> touch() |> check_folders(discover(unchanged_archives()))
      false -> abort(scan, "the library folder #{root} is missing")
    end
  end

  defp check_folders(scan, []) do
    case Repo.exists?(from(manga in Manga, where: fragment("cardinality(?) > 0", manga.files))) do
      true -> abort(scan, "the library folder is empty; nothing was removed")
      false -> reconcile_folders(scan, [])
    end
  end

  defp check_folders(scan, folders), do: reconcile_folders(scan, folders)

  defp unchanged_archives do
    Scan
    |> where([scan], scan.status == "completed")
    |> order_by([scan], desc: scan.started_at, desc: scan.id)
    |> limit(1)
    |> Repo.one()
    |> unchanged_since()
  end

  defp unchanged_since(nil), do: fn _path -> false end

  defp unchanged_since(%Scan{started_at: started_at, errors: errors}) do
    known_paths =
      Mangas.list_source_paths()
      |> MapSet.new()
      |> MapSet.difference(MapSet.new(errors, & &1["path"]))

    &(MapSet.member?(known_paths, &1) and Library.unchanged_since?(&1, started_at))
  end

  defp reconcile_folders(scan, folders) do
    {readable, kept} = Enum.split_with(folders, &Map.has_key?(&1, :page_files))
    unreadable = Enum.filter(kept, &Map.has_key?(&1, :error))
    {servable, unservable} = Enum.split_with(readable, &Library.servable_path?(&1.path))
    result = reconcile(servable, Enum.map(kept, & &1.path))
    Cache.prune()
    Mangas.enqueue_thumbnails()

    scan
    |> Scan.changeset(%{
      found: length(folders) - result.ignored,
      pending: length(result.new),
      updated: result.updated,
      moved: result.moved,
      removed: result.removed,
      errors:
        Enum.map(unservable, &issue(&1.path, ":, \\ are not allowed in folder names")) ++
          Enum.map(unreadable, &issue(&1.path, &1.error))
    })
    |> Repo.update!()
    |> broadcast()
    |> import_new_folders(result.new)
  end

  defp import_new_folders(scan, []), do: complete_if_done(scan.id)

  defp import_new_folders(scan, paths) do
    Enum.each(paths, &enqueue_import(scan.id, &1))
  end

  defp enqueue_import(scan_id, path) do
    case Jobs.enqueue(ImportFolderWorker, [scan_id, path]) do
      {:ok, _jid} -> :ok
      {:error, reason} -> record_import(scan_id, path, {:error, inspect(reason)})
    end
  end

  defp abort(scan, message) do
    finish(scan, "aborted", %{errors: [issue("", message)]})
    :ok
  end

  defp finish(scan, status, attrs) do
    scan
    |> Scan.changeset(Map.merge(attrs, %{status: status, finished_at: now()}))
    |> Repo.update!()
    |> broadcast()
  end

  defp touch(scan) do
    scan
    |> Ecto.Changeset.change(updated_at: now())
    |> Repo.update!()
  end

  @doc """
  The mangas of the library: every folder with pages, out of the sections
  and the series folders, and every archive, with its path relative to the
  library root and its pages. An archive the app can't read comes with an
  `:error` instead of its pages, and one whose path `unchanged?` returns true
  for comes with neither, as it is not opened.

  ## Examples

      iex> discover()
      [
        %{path: "Broken.cbz", error: "could not read the archive: not a readable zip file (:einval)"},
        %{path: "Naruto/Chapter 5", page_files: ["001.jpg", "002.jpg"]}
      ]

  """
  def discover(unchanged? \\ fn _path -> false end) do
    root = Library.root()

    root
    |> child_folders("")
    |> Enum.flat_map(&discover_folder(root, &1, 1, unchanged?))
    |> Kernel.++(archive_mangas(root, "", unchanged?))
    |> Enum.sort_by(& &1.path)
  end

  defp discover_folder(_root, _path, depth, _unchanged?) when depth > @max_depth, do: []

  defp discover_folder(root, path, depth, unchanged?) do
    root
    |> child_folders(path)
    |> Enum.flat_map(&discover_folder(root, &1, depth + 1, unchanged?))
    |> Kernel.++(archive_mangas(root, path, unchanged?))
    |> then(&(own_manga_folder(&1, path) ++ &1))
  end

  defp archive_mangas(root, path, unchanged?) do
    root
    |> child_archives(path)
    |> Enum.flat_map(&archive_manga(unchanged?.(&1), &1))
  end

  defp archive_manga(true = _unchanged?, path), do: [%{path: path}]

  defp archive_manga(false = _unchanged?, path) do
    case Library.pages(path) do
      {:ok, []} -> []
      {:ok, page_files} -> [%{path: path, page_files: page_files}]
      {:error, message} -> [%{path: path, error: "could not read the archive: #{message}"}]
    end
  end

  defp own_manga_folder(subfolders, path) do
    subfolders
    |> Enum.any?(&chapter_of?(&1, path))
    |> Kernel.or(path in @sections or Path.dirname(path) == "series")
    |> manga_unless_series(path)
  end

  defp manga_unless_series(true = _series_folder?, _path), do: []
  defp manga_unless_series(false = _series_folder?, path), do: manga_folder(path)

  defp chapter_of?(%{path: path}, parent), do: Path.dirname(path) == parent

  defp manga_folder(path) do
    case Library.page_files(path) do
      [] -> []
      page_files -> [%{path: path, page_files: page_files}]
    end
  end

  defp child_folders(root, path), do: child_entries(root, path, &File.dir?/1)

  # sobelow_skip ["Traversal"]
  defp child_archives(root, path),
    do: child_entries(root, path, &(Archive.archive_file?(&1) and File.regular?(&1)))

  # sobelow_skip ["Traversal"]
  defp child_entries(root, path, keep?) do
    folder = Path.join(root, path)

    folder
    |> File.ls()
    |> visible_entries()
    |> Enum.filter(&keep?.(Path.join(folder, &1)))
    |> Enum.map(&relative_join(path, &1))
  end

  defp visible_entries({:ok, entries}), do: Enum.reject(entries, &String.starts_with?(&1, "."))
  defp visible_entries({:error, _reason}), do: []

  defp relative_join("", name), do: name
  defp relative_join(path, name), do: Path.join(path, name)

  @doc """
  Brings the mangas in step with `folders`, as returned by `discover/1`:
  follows moved folders, refreshes changed pages and deletes the mangas whose
  folder is gone. The mangas at `kept_paths`, such as the archives that
  didn't change or couldn't be read, are left as they are. Returns the paths of
  the new folders, still to import.

  ## Examples

      iex> reconcile(discover())
      %{new: ["Naruto/Chapter 5"], ignored: 0, moved: 0, removed: 2, updated: 1}

  """
  def reconcile(folders, kept_paths \\ []) do
    sources = Mangas.list_manga_sources()
    known_paths = MapSet.new(sources, & &1.source_path)
    folder_paths = MapSet.new(Enum.map(folders, & &1.path) ++ kept_paths)

    {known, new} = Enum.split_with(folders, &MapSet.member?(known_paths, &1.path))
    {orphans, new} = Enum.split_with(new, &Regex.match?(@upload_source, &1.path))

    missing =
      Enum.reject(sources, &(MapSet.member?(folder_paths, &1.source_path) or &1.files == []))

    new = read_contents(new, missing)
    changed = changed_folders(known, Map.new(sources, &{&1.source_path, &1}))

    Repo.transaction(fn ->
      {moved, new, missing} = follow_moved_folders(new, missing)
      removed = remove_missing(missing)
      updated = refresh_changed_folders(changed)

      %{
        new: Enum.map(new, & &1.path),
        ignored: length(orphans),
        moved: moved,
        removed: removed,
        updated: updated
      }
    end)
    |> then(fn {:ok, result} -> result end)
  end

  defp read_contents(new, [] = _missing), do: new

  defp read_contents(new, _missing),
    do: Enum.map(new, &Map.put(&1, :content, Library.content(&1.path, &1.page_files)))

  defp follow_moved_folders(new, []), do: {0, new, []}

  defp follow_moved_folders(new, missing) do
    new
    |> Enum.reduce({0, [], missing}, &follow_moved_folder/2)
    |> then(fn {moved, new, missing} -> {moved, Enum.reverse(new), missing} end)
  end

  defp follow_moved_folder(%{content: %{content_signature: nil}} = folder, {moved, new, missing}),
    do: {moved, [folder | new], missing}

  defp follow_moved_folder(folder, {moved, new, missing}) do
    case Enum.find(missing, &(&1.content_signature == folder.content.content_signature)) do
      nil ->
        {moved, [folder | new], missing}

      source ->
        move_manga(source, folder)
        {moved + 1, new, List.delete(missing, source)}
    end
  end

  defp move_manga(source, %{content: content} = folder) do
    Manga
    |> where([manga], manga.id == ^source.id)
    |> Repo.update_all(
      set:
        [
          source_path: folder.path,
          files: content.files,
          cover: content.cover,
          updated_at: now()
        ] ++ moved_series_fields(Path.dirname(folder.path), folder.path, source)
    )
  end

  defp moved_series_fields(parent, _path, _manga) when parent in ["." | @sections],
    do: []

  defp moved_series_fields(parent, path, source) do
    parent
    |> folder_series()
    |> series_fields(path, source)
  end

  defp series_fields({nil, _warnings}, _path, _source), do: []
  defp series_fields({%{id: id}, _warnings}, _path, %{original_series_id: id}), do: []

  defp series_fields({original_series, _warnings}, path, source) do
    [
      original_series_id: original_series.id,
      chapter_number:
        path
        |> Library.source_name()
        |> Metadata.parse_series_chapter_number(OriginalSeries.title_names(original_series))
        |> free_chapter_number(original_series.id, source)
    ]
  end

  defp free_chapter_number(nil, _series_id, _source), do: nil

  defp free_chapter_number(chapter_number, series_id, %{language: language, format: format}) do
    from(manga in Manga,
      where:
        manga.original_series_id == ^series_id and manga.chapter_number == ^chapter_number and
          manga.format == ^format and
          fragment("coalesce(?, '') = coalesce(?, '')", manga.language, type(^language, :string))
    )
    |> Repo.exists?()
    |> chapter_number_unless_taken(chapter_number)
  end

  defp chapter_number_unless_taken(true = _taken?, _chapter_number), do: nil
  defp chapter_number_unless_taken(false = _taken?, chapter_number), do: chapter_number

  defp remove_missing([]), do: 0

  defp remove_missing(missing) do
    ids = Enum.map(missing, & &1.id)

    Manga
    |> where([manga], manga.id in ^ids)
    |> Repo.delete_all()
    |> then(fn {count, _rows} -> count end)
  end

  defp changed_folders(known, sources_by_path) do
    known
    |> Enum.map(&{Map.fetch!(sources_by_path, &1.path), &1})
    |> Enum.reject(fn {source, folder} ->
      Library.content_signature(folder.path, folder.page_files) == source.content_signature
    end)
    |> Enum.map(fn {source, folder} ->
      {source.id, folder.path, Library.content(folder.path, folder.page_files)}
    end)
  end

  defp refresh_changed_folders(changed), do: Enum.count(changed, &refresh_changed_folder/1)

  defp refresh_changed_folder({id, path, content}) do
    query = where(Manga, [manga], manga.id == ^id)
    previous_files = query |> select([manga], manga.files) |> Repo.one()

    content
    |> Map.merge(%{source_path: path, updated_at: now()})
    |> Enum.to_list()
    |> then(&Repo.update_all(query, set: &1))

    previous_files != content.files
  end

  @doc """
  Imports one new folder as a manga and records it in the scan. Run by
  `ImportFolderWorker`.

  ## Examples

      iex> run_import(scan.id, "Naruto/Chapter 5")
      :ok

  """
  def run_import(scan_id, path) do
    record_import(scan_id, path, import_folder(path))
  rescue
    exception ->
      log_crash("the import of #{path}", exception, __STACKTRACE__)
      record_import(scan_id, path, {:error, Exception.message(exception)})
  end

  @doc """
  Imports the folder or archive at `path`, relative to the library root, as a
  manga whose pages stay where they are. Returns `{:ok, manga, warnings}`.

  ## Examples

      iex> import_folder("Naruto/Chapter 5")
      {:ok, %Manga{}, []}

      iex> import_folder("Empty folder")
      {:error, "the folder has no pages"}

  """
  def import_folder(path) do
    path
    |> Library.page_files()
    |> import_pages(path)
  end

  defp import_pages([], _path), do: {:error, "the folder has no pages"}

  defp import_pages(page_files, path) do
    case Repo.exists?(from(manga in Manga, where: manga.source_path == ^path)) do
      true -> {:ok, :already_imported}
      false -> create_folder_manga(path, page_files)
    end
  end

  defp create_folder_manga(path, page_files) do
    folder_name = Library.source_name(path)
    content = Library.content(path, page_files)
    {original_series, series_warnings} = parent_original_series(path)
    {metadata_provider, source_metadata} = source_metadata(path)

    metadata =
      folder_name
      |> Metadata.parse_folder_name()
      |> Map.merge(source_metadata)
      |> put_series_chapter_number(original_series, folder_name)

    %{
      "title" => "",
      "alternative_title" => "",
      "artists" => [],
      "tags" => [],
      "characters" => [],
      "series" => [],
      "original_series_id" => original_series_id(original_series)
    }
    |> then(&Metadata.apply(metadata, &1))
    |> Metadata.put_folder_title_if_blank(folder_name)
    |> MangaImports.normalize_params(content.files)
    |> Mangas.create_manga(%{
      source_path: path,
      content_signature: content.content_signature,
      format: content.format,
      cover: content.cover,
      metadata_provider: metadata_provider,
      metadata_status: metadata_status(metadata_provider, original_series)
    })
    |> tap(&fetch_metadata/1)
    |> created_manga(metadata[:id])
    |> add_warnings(series_warnings)
  end

  defp add_warnings({:ok, manga, warnings}, more), do: {:ok, manga, warnings ++ more}
  defp add_warnings(error, _more), do: error

  defp source_metadata(path), do: source_metadata(Archive.format(path), path)

  defp source_metadata(:epub, path) do
    case Library.open_epub(path) do
      {:ok, epub} -> {"epub", EpubMetadata.parse(epub)}
      {:error, _reason} -> {"epub", %{}}
    end
  end

  defp source_metadata(nil = _format, path) do
    path
    |> read_info_text()
    |> info_text_metadata()
  end

  defp source_metadata(_format, path) do
    path
    |> read_comic_info()
    |> ComicInfo.parse()
    |> comic_info_metadata()
  end

  defp comic_info_metadata(metadata) when map_size(metadata) == 0, do: {"folder", %{}}
  defp comic_info_metadata(metadata), do: {"comic_info", metadata}

  defp info_text_metadata(nil), do: {"folder", %{}}
  defp info_text_metadata(info_text), do: {"info_txt", Metadata.parse_info_text(info_text)}

  defp put_series_chapter_number(metadata, nil = _original_series, _folder_name), do: metadata

  defp put_series_chapter_number(%{chapter_number: %Decimal{}} = metadata, _series, _name),
    do: metadata

  defp put_series_chapter_number(metadata, original_series, folder_name) do
    (Metadata.parse_chapter_number(metadata[:title]) ||
       Metadata.parse_series_chapter_number(
         folder_name,
         OriginalSeries.title_names(original_series)
       ))
    |> put_chapter_number(metadata)
  end

  defp put_chapter_number(nil, metadata), do: metadata

  defp put_chapter_number(chapter_number, metadata),
    do: Map.put(metadata, :chapter_number, chapter_number)

  defp metadata_status("folder", nil = _original_series), do: "pending"
  defp metadata_status(_metadata_provider, _original_series), do: nil

  defp fetch_metadata({:ok, %Manga{metadata_status: "pending", id: id}}),
    do: MetadataProviders.enqueue_fetch(:manga, id)

  defp fetch_metadata(created), do: MetadataProviders.enqueue_ebook_check(created)

  defp created_manga({:ok, manga}, requested_id),
    do: {:ok, manga, id_warnings(manga, requested_id)}

  defp created_manga({:error, changeset}, _requested_id),
    do: {:error, changeset_message(changeset)}

  defp id_warnings(_manga, nil), do: []
  defp id_warnings(%Manga{id: id}, id), do: []

  defp id_warnings(%Manga{id: id}, requested_id) do
    Manga
    |> Repo.get(requested_id)
    |> id_taken_message(requested_id, id)
    |> List.wrap()
  end

  defp id_taken_message(nil, requested_id, id),
    do: "id #{requested_id} was not available; the manga got id #{id}"

  defp id_taken_message(%Manga{title: title}, requested_id, id),
    do: "id #{requested_id} is taken by \"#{title}\"; the manga got id #{id}"

  defp changeset_message(changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {message, opts} ->
      Enum.reduce(opts, message, fn {key, value}, message ->
        String.replace(message, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.map_join("; ", fn {field, messages} -> "#{field} #{Enum.join(messages, ", ")}" end)
  end

  defp parent_original_series(path) do
    path
    |> Path.dirname()
    |> folder_series()
  end

  defp folder_series(parent) when parent in ["." | @sections], do: {nil, []}

  defp folder_series("series/" <> _name = parent) do
    Mangas.list_original_series()
    |> Enum.find(&(OriginalSeries.folder_path(&1) == parent))
    |> series_of_folder(parent)
  end

  defp folder_series(parent), do: create_folder_series(parent)

  defp series_of_folder(nil, parent), do: create_folder_series(parent)
  defp series_of_folder(original_series, _parent), do: {original_series, []}

  defp create_folder_series(parent) do
    parent
    |> series_attrs()
    |> Mangas.get_or_create_original_series(%{metadata_status: "pending"})
    |> folder_series_result(parent)
  end

  defp folder_series_result({:ok, original_series, :created}, _parent) do
    MetadataProviders.enqueue_fetch(:series, original_series.id)
    {original_series, []}
  end

  defp folder_series_result({:ok, original_series, :found}, _parent), do: {original_series, []}

  defp folder_series_result({:error, changeset}, parent),
    do: {nil, ["the folder #{parent} could not become a series: #{changeset_message(changeset)}"]}

  defp series_attrs(parent) do
    folder_name = Path.basename(parent)
    metadata = Metadata.parse_folder_name(folder_name)

    %{
      name: Map.get(metadata, :title, folder_name),
      author: series_author(metadata[:artists]),
      cover: series_cover(parent, Library.page_files(parent))
    }
  end

  defp series_author(nil), do: nil
  defp series_author(artists), do: Enum.join(artists, ", ")

  defp series_cover(_parent, []), do: nil

  defp series_cover(parent, [first | _rest] = images) do
    images
    |> Enum.find(first, &(&1 |> Path.rootname() |> String.downcase() == "cover"))
    |> then(&Library.page_urls(parent, [&1]))
    |> hd()
  end

  defp original_series_id(nil), do: ""
  defp original_series_id(original_series), do: to_string(original_series.id)

  # sobelow_skip ["Traversal"]
  defp read_comic_info(path) do
    {:ok, archive} = Library.absolute_path(path)

    Archive.comic_info(archive)
  end

  # sobelow_skip ["Traversal"]
  defp read_info_text(path) do
    {:ok, folder} = Library.absolute_path(path)

    folder
    |> File.ls()
    |> info_file_name()
    |> read_info_file(folder)
  end

  defp info_file_name({:ok, names}), do: Enum.find(names, &(String.downcase(&1) == "info.txt"))
  defp info_file_name({:error, _reason}), do: nil

  defp read_info_file(nil, _folder), do: nil

  # sobelow_skip ["Traversal"]
  defp read_info_file(name, folder) do
    case File.read(Path.join(folder, name)) do
      {:ok, text} -> text
      {:error, _reason} -> nil
    end
  end

  defp record_import(scan_id, path, result) do
    result
    |> import_outcome(path)
    |> then(&update_counters(scan_id, &1))

    complete_if_done(scan_id)
  end

  defp import_outcome({:ok, :already_imported}, _path), do: {[pending: -1], :warnings, []}

  defp import_outcome({:ok, _manga, warnings}, path),
    do: {[pending: -1, created: 1], :warnings, Enum.map(warnings, &issue(path, &1))}

  defp import_outcome({:error, message}, path),
    do: {[pending: -1, failed: 1], :errors, [issue(path, message)]}

  defp update_counters(scan_id, {counters, field, issues}) do
    scan_id
    |> scan_query()
    |> Repo.update_all(inc: counters, set: [updated_at: now()])

    append_issues(scan_id, field, issues)
  end

  defp append_issues(_scan_id, _field, []), do: :ok

  defp append_issues(scan_id, :errors, issues) do
    scan_id
    |> scan_query()
    |> update([scan],
      set: [errors: fragment("? || ?", scan.errors, type(^issues, {:array, :map}))]
    )
    |> Repo.update_all([])
  end

  defp append_issues(scan_id, :warnings, issues) do
    scan_id
    |> scan_query()
    |> update([scan],
      set: [warnings: fragment("? || ?", scan.warnings, type(^issues, {:array, :map}))]
    )
    |> Repo.update_all([])
  end

  defp scan_query(scan_id), do: where(Scan, [scan], scan.id == ^scan_id)

  defp complete_if_done(scan_id) do
    Scan
    |> where([scan], scan.id == ^scan_id and scan.status == "running" and scan.pending <= 0)
    |> Repo.update_all(set: [status: "completed", finished_at: now(), updated_at: now()])

    Scan
    |> Repo.get(scan_id)
    |> broadcast()

    :ok
  end

  defp issue(path, message), do: %{"path" => path, "message" => message}

  defp broadcast(nil), do: nil

  defp broadcast(%Scan{} = scan) do
    Phoenix.PubSub.broadcast(Mangalixir.PubSub, @topic, {:library_scan, scan})
    scan
  end

  defp now, do: DateTime.utc_now(:second)
end
