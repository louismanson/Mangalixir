defmodule Mangalixir.MangaImports do
  @moduledoc """
  Helpers for importing manga metadata and page uploads from selected folders.
  """

  alias Mangalixir.MangaFields
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga

  @collection_params ~w(artists tags files series characters)

  def apply_metadata(params) do
    params["page_files"]
    |> upload_metadata()
    |> apply_upload_metadata(params)
  end

  def normalize_params(params, existing_files \\ nil) do
    params
    |> put_files(existing_files)
    |> Map.delete("page_files")
    |> normalize_original_series_id()
    |> normalize_chapter_number()
    |> default_chapter_title()
    |> split_collection_params()
  end

  def persist_page_uploads(%Manga{} = manga, uploads) do
    case store_page_uploads(uploads, manga.id) do
      [] -> {:ok, manga}
      uploaded_files -> Mangas.update_manga(manga, %{files: uploaded_files})
    end
  end

  defp upload_metadata(uploads) do
    uploads
    |> manga_folder_metadata()
    |> Map.merge(manga_info_metadata(uploads))
  end

  defp apply_upload_metadata(metadata, params) when map_size(metadata) == 0, do: params

  defp apply_upload_metadata(metadata, params) do
    params
    |> put_imported_id(metadata[:id])
    |> put_if_present_and_blank("title", metadata[:title])
    |> put_if_present_and_blank("alternative_title", metadata[:alternative_title])
    |> put_chapter_number_if_blank(metadata[:chapter_number])
    |> put_chapter_folder_title_if_blank(metadata[:chapter_folder_title])
    |> put_collection_if_blank("artists", catalog_values(metadata, :artists, "artist"))
    |> put_single_value_if_blank("circle", catalog_values(metadata, :groups, "circle"))
    |> put_single_value_if_blank("type", catalog_values(metadata, :types, "type"))
    # In the source metadata, "Series" lists the original series the manga parodies.
    |> put_collection_if_blank("series", Map.get(metadata, :series, []))
    |> put_collection_if_blank("characters", catalog_values(metadata, :characters, "character"))
    |> put_collection_if_blank("tags", catalog_values(metadata, :tags, "tag"))
    |> put_single_value_if_blank("language", catalog_values(metadata, :language, "language"))
    |> put_finished_if_blank(metadata[:finished])
  end

  defp catalog_values(metadata, key, kind) do
    metadata
    |> Map.get(key, [])
    |> get_or_create_manga_field_values(kind)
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
      |> put_folder_title_if_blank(folder_name)

    with {:ok, manga} <- Mangas.create_manga(normalize_params(manga_params)),
         {:ok, _manga} <- persist_page_uploads(manga, uploads) do
      Map.update!(import_summary, :imported_count, &(&1 + 1))
    else
      {:error, _changeset} -> Map.update!(import_summary, :skipped_count, &(&1 + 1))
    end
  end

  defp get_or_create_manga_field_values(values, kind) do
    values
    |> Enum.reduce([], fn value, field_values ->
      case MangaFields.get_or_create_manga_field(%{kind: kind, name: value}) do
        {:ok, manga_field} -> [manga_field.name | field_values]
        {:error, _changeset} -> field_values
      end
    end)
    |> Enum.reverse()
    |> Enum.uniq()
  end

  defp manga_info_metadata(uploads) when is_list(uploads) do
    uploads
    |> Enum.find_value(&info_upload_text/1)
    |> parse_manga_info_text()
  end

  defp manga_info_metadata(%Plug.Upload{} = upload) do
    upload
    |> info_upload_text()
    |> parse_manga_info_text()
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

  defp parse_manga_info_text(text) when is_binary(text) do
    text
    |> String.split(~r/\R/u)
    |> Enum.reduce(%{}, fn line, metadata ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          put_manga_info_value(metadata, String.downcase(String.trim(key)), String.trim(value))

        _invalid_line ->
          metadata
      end
    end)
  end

  defp parse_manga_info_text(_text), do: %{}

  defp put_manga_info_value(metadata, "gallery id", value) do
    case parse_metadata_id(value) do
      id when is_integer(id) -> Map.put(metadata, :id, id)
      nil -> metadata
    end
  end

  defp put_manga_info_value(metadata, "title", value) do
    put_manga_info_text(metadata, :title, value)
  end

  defp put_manga_info_value(metadata, "alternative title", value) do
    put_manga_info_text(metadata, :alternative_title, value)
  end

  defp put_manga_info_value(metadata, "alternative_title", value) do
    put_manga_info_value(metadata, "alternative title", value)
  end

  defp put_manga_info_value(metadata, "artists", value) do
    put_manga_info_list(metadata, :artists, value)
  end

  defp put_manga_info_value(metadata, "groups", value) do
    put_manga_info_list(metadata, :groups, value)
  end

  defp put_manga_info_value(metadata, "types", value) do
    put_manga_info_list(metadata, :types, value)
  end

  defp put_manga_info_value(metadata, "series", value) do
    put_manga_info_list(metadata, :series, value)
  end

  defp put_manga_info_value(metadata, "characters", value) do
    put_manga_info_list(metadata, :characters, value)
  end

  defp put_manga_info_value(metadata, "tags", value) do
    put_manga_info_list(metadata, :tags, value)
  end

  defp put_manga_info_value(metadata, "language", value) do
    put_manga_info_list(metadata, :language, value)
  end

  defp put_manga_info_value(metadata, "finished", value) do
    case parse_metadata_boolean(value) do
      boolean when is_boolean(boolean) -> Map.put(metadata, :finished, boolean)
      nil -> metadata
    end
  end

  defp put_manga_info_value(metadata, _key, _value), do: metadata

  defp put_manga_info_text(metadata, key, value) do
    value
    |> usable_metadata_value?()
    |> put_usable_metadata(metadata, key, value)
  end

  defp put_usable_metadata(true = _usable?, metadata, key, value),
    do: Map.put(metadata, key, value)

  defp put_usable_metadata(false = _usable?, metadata, _key, _value), do: metadata

  defp put_manga_info_list(metadata, key, value) do
    value
    |> metadata_values()
    |> put_metadata_list(metadata, key)
  end

  defp put_metadata_list([], metadata, _key), do: metadata
  defp put_metadata_list(values, metadata, key), do: Map.put(metadata, key, values)

  defp metadata_values(value) when is_binary(value) do
    value
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(not usable_metadata_value?(&1)))
  end

  defp metadata_values(_value), do: []

  defp usable_metadata_value?(value) when is_binary(value) do
    value = String.trim(value)

    value != "" and String.downcase(value) != "n/a"
  end

  defp usable_metadata_value?(_value), do: false

  defp manga_folder_metadata(uploads) when is_list(uploads) do
    Enum.find_value(uploads, fn upload ->
      upload
      |> upload_folder_name()
      |> parse_manga_folder_name()
    end) || %{}
  end

  defp manga_folder_metadata(%Plug.Upload{} = upload) do
    upload
    |> upload_folder_name()
    |> parse_manga_folder_name()
  end

  defp manga_folder_metadata(_uploads), do: %{}

  defp upload_folder_name(%Plug.Upload{filename: filename}) when is_binary(filename) do
    folder_segments =
      filename
      |> upload_path_segments()
      |> Enum.drop(-1)

    folder_segments
    |> Enum.find(fn segment -> structured_manga_folder_name?(segment) end)
    |> case do
      nil -> fallback_upload_folder_name(filename)
      folder -> folder
    end
  end

  defp upload_folder_name(_upload), do: nil

  defp structured_manga_folder_name?(segment) when is_binary(segment) do
    Regex.match?(
      ~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)(?:\s+\((?<id>\d+)\))?\s*(?:\[[^\]]+\])?\s*$/u,
      segment
    ) or not is_nil(parse_chapter_number(segment))
  end

  defp structured_manga_folder_name?(_segment), do: false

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

  defp parse_manga_folder_name(folder_name) when is_binary(folder_name) do
    cond do
      result = parse_full_folder_match(folder_name) ->
        result

      result = parse_artist_folder_match(folder_name) ->
        result

      chapter = parse_chapter_number(folder_name) ->
        %{chapter_number: chapter, chapter_folder_title: String.trim(folder_name)}

      String.trim(folder_name) != "" ->
        %{title: String.trim(folder_name)}

      true ->
        %{}
    end
  end

  defp parse_manga_folder_name(_folder_name), do: %{}

  defp parse_full_folder_match(folder_name) do
    case Regex.named_captures(
           ~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)\s+\((?<id>\d+)\)\s*(?:\[[^\]]+\])?\s*$/u,
           folder_name
         ) do
      %{"artist" => artist, "id" => id, "title" => title} ->
        folder_metadata(String.trim(artist), String.trim(title), %{id: String.to_integer(id)})

      _no_match ->
        nil
    end
  end

  defp parse_artist_folder_match(folder_name) do
    case Regex.named_captures(~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)\s*$/u, folder_name) do
      %{"artist" => artist, "title" => title} ->
        folder_metadata(String.trim(artist), String.trim(title), %{})

      _no_match ->
        nil
    end
  end

  defp folder_metadata("", _title, _metadata), do: nil
  defp folder_metadata(_artist, "", _metadata), do: nil

  defp folder_metadata(artist, title, metadata),
    do: Map.merge(metadata, %{artists: [artist], title: title})

  defp parse_metadata_id(value) when is_binary(value) do
    case Integer.parse(String.trim(value)) do
      {id, ""} when id > 0 -> id
      _invalid_id -> nil
    end
  end

  defp parse_metadata_id(_value), do: nil

  defp parse_metadata_boolean(value) when is_binary(value) do
    case value |> String.trim() |> String.downcase() do
      value when value in ["true", "yes", "y", "1", "finished", "complete", "completed"] ->
        true

      value when value in ["false", "no", "n", "0", "unfinished", "incomplete", "ongoing"] ->
        false

      _unknown ->
        nil
    end
  end

  defp parse_metadata_boolean(_value), do: nil

  defp put_imported_id(params, id) when is_integer(id) and id > 0 do
    Map.put(params, :id, id)
  end

  defp put_imported_id(params, _id), do: params

  defp put_if_present_and_blank(params, _key, value) when value in [nil, ""], do: params

  defp put_if_present_and_blank(params, key, value), do: put_if_blank(params, key, value)

  # Official chapters get their default title from the original series instead
  # of the folder name, see `default_chapter_title/1`.
  defp put_folder_title_if_blank(%{"chapter_number" => %Decimal{}} = params, _folder_name),
    do: params

  defp put_folder_title_if_blank(params, folder_name),
    do: put_if_present_and_blank(params, "title", folder_name)

  defp put_chapter_folder_title_if_blank(params, chapter_folder_title) do
    params
    |> Map.get("original_series_id")
    |> blank_param?()
    |> put_chapter_folder_title(params, chapter_folder_title)
  end

  defp put_chapter_folder_title(true = _no_original_series?, params, chapter_folder_title),
    do: put_if_present_and_blank(params, "title", chapter_folder_title)

  defp put_chapter_folder_title(false = _no_original_series?, params, _chapter_folder_title),
    do: params

  defp put_chapter_number_if_blank(params, chapter_number) do
    params
    |> Map.get("original_series_id")
    |> blank_param?()
    |> put_chapter_number(params, chapter_number)
  end

  defp put_chapter_number(true = _no_original_series?, params, _chapter_number), do: params

  defp put_chapter_number(false = _no_original_series?, params, chapter_number),
    do: put_if_present_and_blank(params, "chapter_number", chapter_number)

  defp put_collection_if_blank(params, _key, []), do: params
  defp put_collection_if_blank(params, key, values), do: put_if_blank(params, key, values)

  defp put_finished_if_blank(params, nil), do: params

  defp put_finished_if_blank(params, finished) when is_boolean(finished),
    do: put_if_blank(params, "finished", finished)

  defp put_single_value_if_blank(params, key, [value | _values]),
    do: put_if_blank(params, key, value)

  defp put_single_value_if_blank(params, _key, []), do: params

  defp put_if_blank(params, key, value) do
    params
    |> Map.get(key)
    |> blank_param?()
    |> put_when_blank(params, key, value)
  end

  defp put_when_blank(true = _blank?, params, key, value), do: Map.put(params, key, value)
  defp put_when_blank(false = _blank?, params, _key, _value), do: params

  defp blank_param?(value) when value in [nil, ""], do: true

  defp blank_param?(value) when is_binary(value) do
    String.trim(value) == ""
  end

  defp blank_param?(value) when is_list(value) do
    Enum.all?(value, &blank_param?/1)
  end

  defp blank_param?(_value), do: false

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

  defp upload_dir do
    Application.get_env(:mangalixir, :manga_upload_dir, default_upload_dir())
  end

  defp default_upload_dir do
    :mangalixir
    |> :code.priv_dir()
    |> to_string()
    |> Path.join("static/uploads/mangas")
  end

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

  defp image_upload?(%Plug.Upload{} = upload) do
    image_content_type?(upload.content_type) or image_extension?(upload.filename)
  end

  defp image_upload?(_upload), do: false

  defp image_content_type?(content_type) when is_binary(content_type) do
    String.starts_with?(content_type, "image/")
  end

  defp image_content_type?(_content_type), do: false

  defp image_extension?(filename) when is_binary(filename) do
    Path.extname(filename) in ~w(.jpg .jpeg .png .gif .webp .avif)
  end

  defp image_extension?(_filename), do: false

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

  # Chapter numbers are only inferred for official chapters of an original series.
  defp fallback_chapter_number(%{"original_series_id" => original_series_id} = params)
       when is_integer(original_series_id) do
    title = Map.get(params, "title", "")

    case parse_chapter_number(title) do
      %Decimal{} = chapter_num -> Map.put(params, "chapter_number", chapter_num)
      nil -> Map.put(params, "chapter_number", nil)
    end
  end

  defp fallback_chapter_number(params), do: Map.put(params, "chapter_number", nil)

  def parse_chapter_number(text) when is_binary(text) do
    case Regex.run(~r/(?:cap(?:[íi]tulo)?|ch(?:apter)?\.?)\s*(\d+(?:\.\d+)?)/iu, text) do
      [_, num] ->
        parse_decimal(num)

      nil ->
        case Regex.run(~r/^\s*(\d+(?:\.\d+)?)\s*$/u, text) do
          [_, num] -> parse_decimal(num)
          nil -> nil
        end
    end
  end

  def parse_chapter_number(_), do: nil

  defp parse_decimal(str) do
    case Decimal.parse(str) do
      {dec, ""} -> dec
      _ -> nil
    end
  end

  # An official chapter uploaded without a title is named after its original
  # series and chapter number.
  defp default_chapter_title(
         %{"chapter_number" => %Decimal{} = chapter_number, "original_series_id" => series_id} =
           params
       )
       when is_integer(series_id) do
    params
    |> Map.get("title")
    |> blank_param?()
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
