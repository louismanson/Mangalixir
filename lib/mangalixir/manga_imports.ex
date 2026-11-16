defmodule Mangalixir.MangaImports do
  @moduledoc """
  Imports the mangas an admin uploads: their metadata and their pages.

  The pages of an upload live in a folder of the app, `mangas/<id>`, which
  the library scan recognizes as already imported.
  """

  alias Mangalixir.Library
  alias Mangalixir.MangaImports.Metadata
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga

  @collection_params ~w(artists tags files series characters)

  @doc """
  Fills the blank `params` of the manga form with the metadata of the
  uploaded folder: its name and its `info.txt`.

  ## Examples

      iex> apply_metadata(%{"title" => "", "page_files" => uploads})
      %{"title" => "Naruto 5", "artists" => ["kishimoto_masashi"], "page_files" => uploads}

  """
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
    |> Map.delete("page_files")
    |> normalize_original_series_id()
    |> normalize_chapter_number()
    |> default_chapter_title()
    |> split_collection_params()
  end

  @doc """
  Stores the uploaded pages of a manga in `mangas/<id>`, in place of the
  pages it had.

  ## Examples

      iex> persist_page_uploads(manga, [%Plug.Upload{filename: "001.jpg"}])
      {:ok, %Manga{files: ["/uploads/mangas/12/001.jpg"]}}

      iex> persist_page_uploads(manga, [])
      {:ok, %Manga{}}

  """
  def persist_page_uploads(%Manga{} = manga, uploads) do
    case store_page_uploads(uploads, manga.id) do
      [] -> {:ok, manga}
      uploaded_files -> save_uploaded_files(manga, uploaded_files)
    end
  end

  defp save_uploaded_files(manga, uploaded_files) do
    source_path = "mangas/#{manga.id}"

    with {:ok, manga} <- Mangas.update_manga(manga, %{files: uploaded_files}) do
      Mangas.update_manga_source(manga, %{
        source_path: source_path,
        content_signature: Library.content_signature(source_path),
        metadata_provider: manga.metadata_provider || "upload"
      })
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
  Imports every manga folder in `uploads`.

  When `original_series_id` is given, each folder is imported as an official
  chapter of that original series, numbered from its folder name or metadata.

  ## Examples

      iex> import_many_page_uploads(uploads)
      %{imported_count: 3, skipped_count: 1}

  """
  def import_many_page_uploads(uploads, original_series_id \\ nil) do
    uploads
    |> grouped_manga_uploads()
    |> Enum.reduce(
      %{imported_count: 0, skipped_count: 0},
      &import_manga_upload_group(&1, &2, original_series_id)
    )
  end

  defp import_manga_upload_group({folder_name, uploads}, import_summary, original_series_id) do
    manga_params =
      %{
        "title" => "",
        "alternative_title" => "",
        "artists" => [],
        "tags" => [],
        "characters" => [],
        "series" => [],
        "original_series_id" => to_string(original_series_id || ""),
        "page_files" => uploads
      }
      |> apply_metadata()
      |> Metadata.put_folder_title_if_blank(folder_name)

    with {:ok, manga} <- Mangas.create_manga(normalize_params(manga_params)),
         {:ok, _manga} <- persist_page_uploads(manga, uploads) do
      Map.update!(import_summary, :imported_count, &(&1 + 1))
    else
      {:error, _changeset} -> Map.update!(import_summary, :skipped_count, &(&1 + 1))
    end
  end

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

  defp store_page_uploads(nil, _manga_id), do: []

  defp store_page_uploads(uploads, manga_id) when is_list(uploads) do
    uploads
    |> Enum.filter(&image_upload?/1)
    |> Enum.sort_by(&String.downcase(&1.filename || ""))
    |> store_image_uploads(manga_id)
  end

  defp store_page_uploads(upload, manga_id), do: store_page_uploads([upload], manga_id)

  defp store_image_uploads([], _manga_id), do: []

  # sobelow_skip ["Traversal"]
  defp store_image_uploads(image_uploads, manga_id) do
    manga_dir =
      upload_dir()
      |> manga_upload_dir(manga_id)
      |> tap(&File.rm_rf!/1)
      |> tap(&File.mkdir_p!/1)

    image_uploads
    |> Enum.with_index(1)
    |> Enum.map(&store_page_upload(&1, manga_dir))
  end

  # sobelow_skip ["Traversal"]
  defp store_page_upload({%Plug.Upload{path: path} = upload, index}, manga_dir)
       when is_binary(path) do
    filename = page_filename(upload.filename, index)

    File.cp!(path, Path.join(manga_dir, filename))

    "/uploads/mangas/#{Path.basename(manga_dir)}/#{filename}"
  end

  defp upload_dir, do: Library.path("mangas")

  defp manga_upload_dir(upload_dir, manga_id) do
    Path.join(upload_dir, Integer.to_string(manga_id))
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
