defmodule Mangalixir.MangaImports do
  @moduledoc """
  Imports the mangas an admin uploads: their metadata and their pages.

  An upload is kept in the library under its title: the pages of an official
  chapter in the folder of its series, `series/<Series>/<Title>`, those of
  any other manga in `mangas/<Title>`, and an EPUB beside them as
  `<Title>.epub`, standalone ones in `ebooks/`. A title already taken there
  is numbered, as "Title (2)". The library scan recognizes them as already
  imported.
  """

  alias Mangalixir.Library
  alias Mangalixir.Library.Archive
  alias Mangalixir.Library.Epub
  alias Mangalixir.MangaImports.EpubMetadata
  alias Mangalixir.MangaImports.Metadata
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.MetadataProviders

  @collection_params ~w(artists tags files series characters)

  @doc """
  Fills the blank `params` of the manga form with the metadata of the
  uploaded folder, its name and its `info.txt`, or of the uploaded EPUB.

  ## Examples

      iex> apply_metadata(%{"title" => "", "page_files" => uploads})
      %{"title" => "Naruto 5", "artists" => ["kishimoto_masashi"], "page_files" => uploads}

  """
  def apply_metadata(%{"ebook_file" => %Plug.Upload{filename: filename} = upload} = params) do
    folder_name = Library.source_name(filename)

    folder_name
    |> Metadata.parse_folder_name()
    |> Map.merge(ebook_metadata(upload))
    |> Metadata.apply(params)
    |> Metadata.put_folder_title_if_blank(folder_name)
  end

  def apply_metadata(params) do
    params["page_files"]
    |> upload_metadata()
    |> Metadata.apply(params)
  end

  @doc """
  Turns the params of the manga form into the attrs of a manga: lists split
  by commas, the chapter number as a decimal, and `existing_files` as the
  pages. An official chapter without a title is named after its series and
  number, and only official chapters get a chapter number inferred.

  ## Examples

      iex> normalize_params(%{"title" => "Naruto", "tags" => "action, ninja"})
      %{"title" => "Naruto", "tags" => ["action", "ninja"], "files" => [], ...}

  """
  def normalize_params(params, existing_files \\ nil) do
    params
    |> put_files(existing_files)
    |> Map.drop(["page_files", "ebook_file"])
    |> normalize_original_series_id()
    |> normalize_chapter_number()
    |> default_chapter_title()
    |> split_collection_params()
  end

  @doc """
  Stores the uploaded pages of a manga in a folder named after it, in place
  of the pages it had.

  ## Examples

      iex> persist_page_uploads(manga, [%Plug.Upload{filename: "001.jpg"}])
      {:ok, %Manga{files: ["/uploads/mangas/Moon%20Drift/0001.jpg"]}}

      iex> persist_page_uploads(manga, [])
      {:ok, %Manga{}}

  """
  def persist_page_uploads(%Manga{} = manga, uploads) do
    uploads
    |> List.wrap()
    |> Enum.filter(&image_upload?/1)
    |> persist_images(manga)
  end

  defp persist_images([], manga), do: {:ok, manga}

  defp persist_images(image_uploads, manga) do
    with {:ok, manga} <- Mangas.update_manga_source(manga, %{format: "images"}) do
      remove_uploaded_source(manga)
      source_path = upload_path(manga, "")
      files = store_image_uploads(image_uploads, source_path)

      save_source(manga, source_path, %{files: files}, "upload")
    end
  end

  @doc """
  Where an upload of the manga goes, as the folder and the name without
  `extension`: the folder of its series for an official chapter, else
  `mangas/` for pages and `ebooks/` for an EPUB.

  ## Examples

      iex> upload_location(%Manga{title: "Naruto 5", original_series_id: 3}, "")
      {"series/Naruto", "Naruto 5"}

      iex> upload_location(%Manga{title: "Overlord: 1"}, ".epub")
      {"ebooks", "Overlord 1"}

  """
  def upload_location(%Manga{title: title} = manga, extension),
    do: {upload_folder(manga, extension), Library.folder_name(title)}

  defp upload_folder(%Manga{original_series_id: nil}, ".epub"), do: "ebooks"
  defp upload_folder(%Manga{original_series_id: nil}, _extension), do: "mangas"

  defp upload_folder(%Manga{original_series_id: id}, _extension) do
    id
    |> Mangas.get_original_series!()
    |> OriginalSeries.folder_path()
  end

  # shortcut: a scan may list the folder before save_source/4 saves its path;
  # LibraryScan.import_folder/1 checks the path again before importing it.
  defp upload_path(manga, extension) do
    {folder, name} = upload_location(manga, extension)

    Library.free_path(folder, name, extension)
  end

  defp remove_uploaded_source(%Manga{source_path: path} = manga) do
    manga
    |> Manga.scanned?()
    |> remove_unless_scanned(path)
  end

  defp remove_unless_scanned(true = _scanned?, _path), do: :ok
  defp remove_unless_scanned(false = _scanned?, path), do: Library.remove_folder(path)

  defp save_source(manga, source_path, content, provider) do
    content =
      source_path
      |> Library.content(Library.page_files(source_path))
      |> Map.merge(content)

    with {:ok, manga} <- Mangas.update_manga(manga, Map.take(content, [:files])) do
      content
      |> Map.take([:content_signature, :format, :cover])
      |> Map.merge(%{
        source_path: source_path,
        metadata_provider: manga.metadata_provider || provider
      })
      |> then(&Mangas.update_manga_source(manga, &1))
    end
  end

  @doc """
  Checks the app can read an uploaded EPUB. The error is one of
  `Mangalixir.Library.Epub.open/1`. Without an upload there is nothing to
  check.

  ## Examples

      iex> check_ebook(%Plug.Upload{filename: "Overlord 1.epub"})
      :ok

      iex> check_ebook(%Plug.Upload{filename: "notes.txt"})
      {:error, :not_epub}

      iex> check_ebook(nil)
      :ok

  """
  def check_ebook(%Plug.Upload{filename: filename, path: path}) do
    filename
    |> Archive.format()
    |> check_ebook_file(path)
  end

  def check_ebook(_no_upload), do: :ok

  defp check_ebook_file(:epub, path) do
    with {:ok, _epub} <- Epub.open(path), do: :ok
  end

  defp check_ebook_file(_format, _path), do: {:error, :not_epub}

  @doc """
  Stores the uploaded EPUB of a manga as `<Title>.epub`, in place of the
  pages it had.

  ## Examples

      iex> persist_ebook_upload(manga, %Plug.Upload{filename: "Overlord 1.epub"})
      {:ok, %Manga{source_path: "ebooks/Overlord 1.epub", format: "ebook"}}

  """
  # sobelow_skip ["Traversal"]
  def persist_ebook_upload(%Manga{} = manga, %Plug.Upload{path: path} = upload) do
    with {:ok, manga} <- Mangas.update_manga_source(manga, ebook_source(upload)) do
      remove_uploaded_source(manga)
      source_path = upload_path(manga, ".epub")
      {:ok, target} = Library.absolute_path(source_path)

      File.mkdir_p!(Path.dirname(target))
      File.cp!(path, target)

      manga
      |> save_source(source_path, %{}, "epub")
      |> tap(&MetadataProviders.enqueue_ebook_check/1)
    end
  end

  defp ebook_metadata(%Plug.Upload{path: path}) do
    case Epub.open(path) do
      {:ok, epub} -> EpubMetadata.parse(epub)
      {:error, _reason} -> %{}
    end
  end

  defp upload_metadata(uploads) do
    uploads
    |> manga_folder_metadata()
    |> Map.merge(manga_info_metadata(uploads))
  end

  defp put_files(params, files) when is_list(files), do: Map.put(params, "files", files)
  defp put_files(params, _files), do: Map.put_new(params, "files", [])

  defp split_collection_params(params) do
    Enum.reduce(
      @collection_params,
      params,
      &Map.update(&2, &1, [], fn value -> split_collection(value) end)
    )
  end

  @doc """
  Imports every manga folder in `uploads`, and every EPUB as a manga of its
  own.

  When `original_series_id` is given, each one is imported as an official
  chapter of that original series, numbered from its name or metadata.

  ## Examples

      iex> import_many_page_uploads(uploads)
      %{imported_count: 3, skipped_count: 1}

  """
  def import_many_page_uploads(uploads, original_series_id \\ nil) do
    {ebooks, pages} = uploads |> List.wrap() |> Enum.split_with(&ebook_upload?/1)

    pages
    |> grouped_manga_uploads()
    |> Enum.map(&import_manga_upload_group(&1, original_series_id))
    |> Enum.concat(Enum.map(ebooks, &import_ebook_upload(&1, original_series_id)))
    |> Enum.reduce(%{imported_count: 0, skipped_count: 0}, &count_import/2)
  end

  defp count_import({:ok, _manga}, summary), do: Map.update!(summary, :imported_count, &(&1 + 1))

  defp count_import({:error, _reason}, summary),
    do: Map.update!(summary, :skipped_count, &(&1 + 1))

  defp import_manga_upload_group({folder_name, uploads}, original_series_id) do
    manga_params =
      original_series_id
      |> import_params()
      |> Map.put("page_files", uploads)
      |> apply_metadata()
      |> Metadata.put_folder_title_if_blank(folder_name)

    with {:ok, manga} <- Mangas.create_manga(normalize_params(manga_params)) do
      persist_page_uploads(manga, uploads)
    end
  end

  defp import_ebook_upload(upload, original_series_id) do
    with :ok <- check_ebook(upload) do
      original_series_id
      |> import_params()
      |> Map.put("ebook_file", upload)
      |> create_with_ebook()
    end
  end

  @doc """
  Creates a manga from the params of its form and the uploaded EPUB in them,
  which `check_ebook/1` found readable.

  ## Examples

      iex> create_with_ebook(%{"title" => "", "ebook_file" => %Plug.Upload{filename: "Overlord 1.epub"}})
      {:ok, %Manga{title: "Overlord, Vol. 1", format: "ebook"}}

  """
  def create_with_ebook(%{"ebook_file" => upload} = params) do
    params
    |> apply_metadata()
    |> normalize_params()
    |> Mangas.create_manga(ebook_source(upload))
    |> persist_created_ebook(upload)
  end

  defp ebook_source(%Plug.Upload{path: path}) do
    {:ok, epub} = Epub.open(path)

    %{format: epub.layout}
  end

  defp persist_created_ebook({:ok, manga}, upload), do: persist_ebook_upload(manga, upload)
  defp persist_created_ebook(error, _upload), do: error

  defp import_params(original_series_id) do
    %{
      "title" => "",
      "alternative_title" => "",
      "artists" => [],
      "tags" => [],
      "characters" => [],
      "series" => [],
      "original_series_id" => to_string(original_series_id || "")
    }
  end

  defp ebook_upload?(%Plug.Upload{filename: filename}), do: Archive.format(filename) == :epub
  defp ebook_upload?(_upload), do: false

  defp manga_info_metadata(uploads) when is_list(uploads) do
    uploads
    |> Enum.find_value(&info_upload_text/1)
    |> Metadata.parse_info_text()
  end

  defp manga_info_metadata(%Plug.Upload{} = upload) do
    upload
    |> info_upload_text()
    |> Metadata.parse_info_text()
  end

  defp manga_info_metadata(_uploads), do: %{}

  defp info_upload_text(%Plug.Upload{filename: filename, path: path})
       when is_binary(filename) and is_binary(path) do
    filename
    |> upload_path_segments()
    |> List.last()
    |> String.downcase()
    |> read_info_text(path)
  end

  defp info_upload_text(_upload), do: nil

  # sobelow_skip ["Traversal"]
  defp read_info_text("info.txt", path) do
    path
    |> File.read()
    |> info_text()
  end

  defp read_info_text(_basename, _path), do: nil

  defp info_text({:ok, text}), do: text
  defp info_text({:error, _reason}), do: nil

  defp manga_folder_metadata(uploads) when is_list(uploads) do
    Enum.find_value(uploads, fn upload ->
      upload
      |> upload_folder_name()
      |> Metadata.parse_folder_name()
    end) || %{}
  end

  defp manga_folder_metadata(%Plug.Upload{} = upload) do
    upload
    |> upload_folder_name()
    |> Metadata.parse_folder_name()
  end

  defp manga_folder_metadata(_uploads), do: %{}

  defp upload_folder_name(%Plug.Upload{filename: filename}) when is_binary(filename) do
    folder_segments =
      filename
      |> upload_path_segments()
      |> Enum.drop(-1)

    folder_segments
    |> Enum.find(fn segment -> Metadata.structured_folder_name?(segment) end)
    |> case do
      nil -> fallback_upload_folder_name(filename)
      folder -> folder
    end
  end

  defp upload_folder_name(_upload), do: nil

  defp fallback_upload_folder_name(filename) do
    filename
    |> upload_path_segments()
    |> case do
      [_parent, folder, _file | _rest] -> folder
      [folder, _file | _rest] -> folder
      _filename_only -> nil
    end
  end

  defp grouped_manga_uploads(uploads) when is_list(uploads) do
    upload_depth = bulk_upload_depth(uploads)

    uploads
    |> Enum.group_by(&bulk_upload_folder_name(&1, upload_depth))
    |> Map.delete(nil)
    |> Map.to_list()
  end

  defp grouped_manga_uploads(%Plug.Upload{} = upload), do: grouped_manga_uploads([upload])

  defp grouped_manga_uploads(_uploads), do: []

  defp bulk_upload_folder_name(%Plug.Upload{filename: filename}, upload_depth)
       when is_binary(filename) do
    filename
    |> upload_path_segments()
    |> case do
      [_parent, folder, _file | _rest] when upload_depth == :nested -> folder
      [folder, _file | _rest] when upload_depth == :flat -> folder
      _upload_without_manga_folder -> nil
    end
  end

  defp bulk_upload_folder_name(_upload, _upload_depth), do: nil

  defp bulk_upload_depth(uploads) do
    uploads
    |> Enum.any?(&(upload_path_depth(&1) >= 3))
    |> upload_depth()
  end

  defp upload_depth(true = _nested?), do: :nested
  defp upload_depth(false = _nested?), do: :flat

  defp upload_path_depth(%Plug.Upload{filename: filename}) when is_binary(filename) do
    filename
    |> upload_path_segments()
    |> length()
  end

  defp upload_path_depth(_upload), do: 0

  defp upload_path_segments(filename) do
    String.split(filename, ~r/[\/\\]/u, trim: true)
  end

  # sobelow_skip ["Traversal"]
  defp store_image_uploads(image_uploads, source_path) do
    {:ok, manga_dir} = Library.absolute_path(source_path)
    File.mkdir_p!(manga_dir)

    image_uploads
    |> Enum.sort_by(&String.downcase(&1.filename || ""))
    |> Enum.with_index(1)
    |> Enum.map(&store_page_upload(&1, manga_dir))
    |> then(&Library.page_urls(source_path, &1))
  end

  # sobelow_skip ["Traversal"]
  defp store_page_upload({%Plug.Upload{path: path} = upload, index}, manga_dir)
       when is_binary(path) do
    filename = page_filename(upload.filename, index)

    File.cp!(path, Path.join(manga_dir, filename))

    filename
  end

  defp page_filename(filename, index) do
    extension =
      filename
      |> Path.extname()
      |> String.downcase()

    "#{String.pad_leading(Integer.to_string(index), 4, "0")}#{extension}"
  end

  defp split_collection(value) when is_binary(value) do
    value
    |> String.split([",", "\n"], trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp split_collection(value) when is_list(value) do
    value
    |> Enum.map(&to_string/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp split_collection(_value) do
    []
  end

  defp normalize_original_series_id(%{"original_series_id" => ""} = params),
    do: Map.put(params, "original_series_id", nil)

  defp normalize_original_series_id(%{"original_series_id" => id} = params) when is_binary(id) do
    case Integer.parse(id) do
      {id, ""} when id > 0 -> Map.put(params, "original_series_id", id)
      _invalid_id -> Map.put(params, "original_series_id", nil)
    end
  end

  defp normalize_original_series_id(params), do: params

  defp normalize_chapter_number(%{"chapter_number" => val} = params)
       when is_binary(val) and val != "" do
    case Decimal.parse(String.trim(val)) do
      {num, ""} -> Map.put(params, "chapter_number", num)
      _invalid -> fallback_chapter_number(Map.delete(params, "chapter_number"))
    end
  end

  defp normalize_chapter_number(%{"chapter_number" => val} = params) when is_integer(val) do
    Map.put(params, "chapter_number", Decimal.new(val))
  end

  defp normalize_chapter_number(%{"chapter_number" => %Decimal{}} = params), do: params

  defp normalize_chapter_number(params) do
    fallback_chapter_number(Map.delete(params, "chapter_number"))
  end

  defp fallback_chapter_number(%{"original_series_id" => original_series_id} = params)
       when is_integer(original_series_id) do
    title = Map.get(params, "title", "")

    case Metadata.parse_chapter_number(title) do
      %Decimal{} = chapter_num -> Map.put(params, "chapter_number", chapter_num)
      nil -> Map.put(params, "chapter_number", nil)
    end
  end

  defp fallback_chapter_number(params), do: Map.put(params, "chapter_number", nil)

  @doc """
  The chapter number a text names, see `Metadata.parse_chapter_number/1`.

  ## Examples

      iex> parse_chapter_number("Chapter 5")
      Decimal.new("5")

  """
  defdelegate parse_chapter_number(text), to: Metadata

  defp image_upload?(%Plug.Upload{content_type: "image/" <> _subtype}), do: true
  defp image_upload?(%Plug.Upload{filename: filename}), do: Metadata.image_file?(filename)
  defp image_upload?(_upload), do: false

  defp default_chapter_title(
         %{"chapter_number" => %Decimal{} = chapter_number, "original_series_id" => series_id} =
           params
       )
       when is_integer(series_id) do
    params
    |> Map.get("title")
    |> Metadata.blank?()
    |> put_default_chapter_title(params, series_id, chapter_number)
  end

  defp default_chapter_title(params), do: params

  defp put_default_chapter_title(false = _blank_title?, params, _series_id, _chapter_number),
    do: params

  defp put_default_chapter_title(true = _blank_title?, params, series_id, chapter_number) do
    series_id
    |> Mangas.get_original_series()
    |> put_series_chapter_title(params, chapter_number)
  end

  defp put_series_chapter_title(nil, params, _chapter_number), do: params

  defp put_series_chapter_title(original_series, params, chapter_number),
    do: Map.put(params, "title", Manga.default_chapter_title(original_series, chapter_number))
end
