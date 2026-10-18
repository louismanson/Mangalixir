defmodule Mangalixir.MangaImports do
  @moduledoc """
  Helpers for importing manga metadata and page uploads from selected folders.
  """

  alias Mangalixir.MangaFields
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga

  def apply_metadata(params) do
    metadata =
      params["page_files"]
      |> manga_folder_metadata()
      |> Map.merge(manga_info_metadata(params["page_files"]))

    if metadata == %{} do
      params
    else
      artist_values =
        metadata |> Map.get(:artists, []) |> get_or_create_manga_field_values("artist")

      circle_values =
        metadata |> Map.get(:groups, []) |> get_or_create_manga_field_values("circle")

      type_values = metadata |> Map.get(:types, []) |> get_or_create_manga_field_values("type")

      parody_values =
        metadata
        |> Map.get(:series, [])
        |> get_or_create_manga_field_values("series")

      character_values =
        metadata
        |> Map.get(:characters, [])
        |> get_or_create_manga_field_values("character")

      tag_values = metadata |> Map.get(:tags, []) |> get_or_create_manga_field_values("tag")

      language_values =
        metadata
        |> Map.get(:language, [])
        |> get_or_create_manga_field_values("language")

      params
      |> put_imported_id(metadata[:id])
      |> put_if_present_and_blank("title", metadata[:title])
      |> put_if_present_and_blank("alternative_title", metadata[:alternative_title])
      |> put_collection_if_blank("artists", artist_values)
      |> put_single_value_if_blank("circle", circle_values)
      |> put_single_value_if_blank("type", type_values)
      |> put_collection_if_blank("parodys", parody_values)
      |> put_collection_if_blank("characters", character_values)
      |> put_collection_if_blank("tags", tag_values)
      |> put_single_value_if_blank("language", language_values)
      |> put_finished_if_blank(metadata[:finished])
    end
  end

  def normalize_params(params, existing_files \\ nil) do
    params =
      if is_list(existing_files) do
        Map.put(params, "files", existing_files)
      else
        Map.put_new(params, "files", [])
      end

    params = Map.delete(params, "page_files")

    params
    |> normalize_series_id()
    |> normalize_chapter_number()
    |> default_chapter_title()
    |> then(fn params ->
      Enum.reduce(~w(artists tags files parodys characters), params, fn key, normalized_params ->
        Map.update(normalized_params, key, [], &split_collection/1)
      end)
    end)
  end

  def persist_page_uploads(%Manga{} = manga, uploads) do
    case store_page_uploads(uploads, manga.id) do
      [] -> {:ok, manga}
      uploaded_files -> Mangas.update_manga(manga, %{files: uploaded_files})
    end
  end

  def import_many_page_uploads(uploads) do
    uploads
    |> grouped_manga_uploads()
    |> Enum.reduce(%{imported_count: 0, skipped_count: 0}, &import_manga_upload_group/2)
  end

  defp import_manga_upload_group({folder_name, uploads}, import_summary) do
    manga_params =
      %{
        "title" => "",
        "alternative_title" => "",
        "artists" => [],
        "tags" => [],
        "characters" => [],
        "parodys" => [],
        "series_id" => "",
        "page_files" => uploads
      }
      |> apply_metadata()
      |> put_if_present_and_blank("title", folder_name)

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

  # sobelow_skip ["Traversal"]
  defp info_upload_text(%Plug.Upload{filename: filename, path: path})
       when is_binary(filename) and is_binary(path) do
    basename =
      filename
      |> String.split(~r/[\/\\]/u, trim: true)
      |> List.last()
      |> String.downcase()

    if basename == "info.txt" do
      case File.read(path) do
        {:ok, text} -> text
        {:error, _reason} -> nil
      end
    end
  end

  defp info_upload_text(_upload), do: nil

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
    if usable_metadata_value?(value), do: Map.put(metadata, :title, value), else: metadata
  end

  defp put_manga_info_value(metadata, "alternative title", value) do
    if usable_metadata_value?(value),
      do: Map.put(metadata, :alternative_title, value),
      else: metadata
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

  defp put_manga_info_list(metadata, key, value) do
    values = metadata_values(value)

    if values == [] do
      metadata
    else
      Map.put(metadata, key, values)
    end
  end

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
    filename
    |> upload_path_segments()
    |> Enum.find(fn segment -> parse_manga_folder_name(segment) != %{} end)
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
    if Enum.any?(uploads, &(upload_path_depth(&1) >= 3)), do: :nested, else: :flat
  end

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
    case Regex.named_captures(
           ~r/^\s*\[(?<artist>[^\]]+)\]\s+(?<title>.+?)\s+\((?<id>\d+)\)\s*(?:\[[^\]]+\])?\s*$/u,
           folder_name
         ) do
      %{"artist" => artist, "id" => id, "title" => title} ->
        artist = String.trim(artist)
        title = String.trim(title)

        if artist == "" or title == "" do
          %{}
        else
          %{artists: [artist], id: String.to_integer(id), title: title}
        end

      _no_match ->
        %{}
    end
  end

  defp parse_manga_folder_name(_folder_name), do: %{}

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

  defp put_if_present_and_blank(params, key, value) do
    if blank_param?(Map.get(params, key)) do
      Map.put(params, key, value)
    else
      params
    end
  end

  defp put_collection_if_blank(params, _key, []), do: params

  defp put_collection_if_blank(params, key, values) do
    if blank_param?(Map.get(params, key)), do: Map.put(params, key, values), else: params
  end

  defp put_finished_if_blank(params, nil), do: params

  defp put_finished_if_blank(params, finished) when is_boolean(finished) do
    if blank_param?(Map.get(params, "finished")),
      do: Map.put(params, "finished", finished),
      else: params
  end

  defp put_single_value_if_blank(params, key, [value | _values]) do
    if blank_param?(Map.get(params, key)), do: Map.put(params, key, value), else: params
  end

  defp put_single_value_if_blank(params, _key, []), do: params

  defp blank_param?(value) when value in [nil, ""], do: true

  defp blank_param?(value) when is_binary(value) do
    String.trim(value) == ""
  end

  defp blank_param?(value) when is_list(value) do
    Enum.all?(value, &blank_param?/1)
  end

  defp blank_param?(_value), do: false

  defp store_page_uploads(nil, _manga_id), do: []

  # sobelow_skip ["Traversal"]
  defp store_page_uploads(uploads, manga_id) when is_list(uploads) do
    image_uploads =
      uploads
      |> Enum.filter(&image_upload?/1)
      |> Enum.sort_by(&String.downcase(&1.filename || ""))

    if image_uploads == [] do
      []
    else
      upload_dir = upload_dir()
      manga_dir = manga_upload_dir(upload_dir, manga_id)

      File.mkdir_p!(manga_dir)

      image_uploads
      |> Enum.with_index(1)
      |> Enum.map(&store_page_upload(&1, manga_dir))
    end
  end

  defp store_page_uploads(upload, manga_id), do: store_page_uploads([upload], manga_id)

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

  defp normalize_series_id(%{"series_id" => ""} = params), do: Map.put(params, "series_id", nil)

  defp normalize_series_id(%{"series_id" => series_id} = params) when is_binary(series_id) do
    case Integer.parse(series_id) do
      {id, ""} when id > 0 -> Map.put(params, "series_id", id)
      _invalid_id -> Map.put(params, "series_id", nil)
    end
  end

  defp normalize_series_id(params), do: params

  defp normalize_chapter_number(%{"chapter_number" => ""} = params) do
    Map.put(params, "chapter_number", nil)
  end

  defp normalize_chapter_number(%{"chapter_number" => val} = params) when is_binary(val) do
    case Decimal.parse(String.trim(val)) do
      {num, ""} -> Map.put(params, "chapter_number", num)
      _invalid -> Map.put(params, "chapter_number", nil)
    end
  end

  defp normalize_chapter_number(%{"chapter_number" => val} = params) when is_integer(val) do
    Map.put(params, "chapter_number", Decimal.new(val))
  end

  defp normalize_chapter_number(%{"chapter_number" => %Decimal{}} = params), do: params

  defp normalize_chapter_number(params) do
    case Map.get(params, "series_id") do
      id when is_integer(id) and id > 0 ->
        title = Map.get(params, "title", "")

        case parse_chapter_number(title) do
          %Decimal{} = chapter_num -> Map.put(params, "chapter_number", chapter_num)
          nil -> params
        end

      _no_series ->
        params
    end
  end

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

  defp default_chapter_title(%{"title" => title} = params) when title in ["", nil] do
    case Map.get(params, "chapter_number") do
      %Decimal{} = num -> Map.put(params, "title", "Capítulo #{num}")
      _ -> params
    end
  end

  defp default_chapter_title(params), do: params
end
