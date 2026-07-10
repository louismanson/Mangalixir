defmodule HitoFakWeb.PageController do
  use HitoFakWeb, :controller

  alias HitoFak.MangaFields
  alias HitoFak.MangaFields.MangaField
  alias HitoFak.Mangas
  alias HitoFak.Mangas.Manga

  import Phoenix.Component, only: [to_form: 1]

  @manga_gallery_page_size 40

  def home(conn, _params) do
    mangas = Mangas.list_mangas()

    render(conn, :home, mangas: mangas)
  end

  def tags(conn, _params) do
    tag_usage_counts =
      Mangas.list_mangas()
      |> Enum.flat_map(& &1.tags)
      |> Enum.frequencies()

    tags =
      "tag"
      |> MangaFields.list_manga_fields()
      |> Enum.map(fn tag ->
        %{name: tag.name, manga_count: Map.get(tag_usage_counts, tag.name, 0)}
      end)

    render(conn, :tags, tags: tags)
  end

  def show_manga(conn, %{"id" => id} = params) do
    manga = Mangas.get_manga!(id)
    gallery_page_number = gallery_page_number(params["page"], manga.files)
    gallery_page_count = gallery_page_count(manga.files)

    render(conn, :show_manga,
      manga: manga,
      manga_gallery_page_size: @manga_gallery_page_size,
      manga_gallery_page_number: gallery_page_number,
      manga_gallery_page_count: gallery_page_count,
      manga_gallery_previous_page: previous_page(gallery_page_number),
      manga_gallery_next_page: next_gallery_page(gallery_page_number, gallery_page_count),
      manga_gallery_files: gallery_files(manga.files, gallery_page_number)
    )
  end

  def show_manga_page(conn, %{"id" => id, "page" => page}) do
    manga = Mangas.get_manga!(id)
    page_count = length(manga.files)

    with {page_number, ""} <- Integer.parse(page),
         true <- page_count > 0,
         true <- page_number >= 1 and page_number <= page_count,
         page_file when is_binary(page_file) <- Enum.at(manga.files, page_number - 1) do
      render(conn, :show_manga_page,
        manga: manga,
        page_file: page_file,
        page_number: page_number,
        page_count: page_count,
        previous_page: previous_page(page_number),
        next_page: next_page(page_number, page_count)
      )
    else
      _invalid_page ->
        conn
        |> put_flash(:error, gettext("That page is not available."))
        |> redirect(to: ~p"/mangas/#{manga}")
    end
  end

  def admin(conn, _params) do
    mangas = Mangas.list_mangas()

    render(conn, :admin,
      mangas: mangas,
      manga_count: length(mangas),
      page_count: Enum.reduce(mangas, 0, fn manga, total -> total + length(manga.files) end),
      tag_count: mangas |> Enum.flat_map(& &1.tags) |> Enum.uniq() |> length()
    )
  end

  def new_manga(conn, _params) do
    render_manga_form(conn, Mangas.change_manga(%Manga{}),
      page_title: gettext("New manga"),
      page_description:
        gettext("Load the manga metadata and select the folder that contains its image pages."),
      form_action: ~p"/admin/mangas",
      form_method: "post",
      submit_label: gettext("Load manga")
    )
  end

  def manga_fields(conn, _params) do
    render_manga_fields(conn, MangaFields.change_manga_field(%MangaField{}))
  end

  def create_manga_field(conn, %{"manga_field" => manga_field_params}) do
    case MangaFields.create_manga_field(normalize_manga_field_params(manga_field_params)) do
      {:ok, _manga_field} ->
        conn
        |> put_flash(:info, gettext("Field created successfully."))
        |> redirect(to: ~p"/admin/manga-fields")

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the field details."))
        |> render_manga_fields(changeset, :unprocessable_entity)
    end
  end

  def delete_manga_field(conn, %{"id" => id}) do
    manga_field = MangaFields.get_manga_field!(id)
    {:ok, _manga_field} = MangaFields.delete_manga_field(manga_field)

    conn
    |> put_flash(:info, gettext("Field deleted successfully."))
    |> redirect(to: ~p"/admin/manga-fields")
  end

  def create_manga(conn, %{"manga" => manga_params}) do
    manga_params = put_folder_metadata(manga_params)
    page_uploads = manga_params["page_files"]

    case Mangas.create_manga(normalize_manga_params(manga_params)) do
      {:ok, manga} ->
        case persist_page_uploads(manga, page_uploads) do
          {:ok, _manga} ->
            conn
            |> put_flash(:info, gettext("Manga loaded successfully."))
            |> redirect(to: ~p"/admin")

          {:error, changeset} ->
            conn
            |> put_flash(:error, gettext("Please review the manga details."))
            |> render_manga_form(
              changeset,
              status: :unprocessable_entity,
              page_title: gettext("New manga"),
              page_description:
                gettext(
                  "Load the manga metadata and select the folder that contains its image pages."
                ),
              form_action: ~p"/admin/mangas",
              form_method: "post",
              submit_label: gettext("Load manga")
            )
        end

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the manga details."))
        |> render_manga_form(
          changeset,
          status: :unprocessable_entity,
          page_title: gettext("New manga"),
          page_description:
            gettext(
              "Load the manga metadata and select the folder that contains its image pages."
            ),
          form_action: ~p"/admin/mangas",
          form_method: "post",
          submit_label: gettext("Load manga")
        )
    end
  end

  def edit_manga(conn, %{"id" => id}) do
    manga = Mangas.get_manga!(id)

    render_manga_form(conn, Mangas.change_manga(manga),
      manga: manga,
      page_title: gettext("Edit manga"),
      page_description:
        gettext("Update metadata or replace the current image pages with a new folder."),
      form_action: ~p"/admin/mangas/#{manga}",
      form_method: "put",
      submit_label: gettext("Save changes")
    )
  end

  def update_manga(conn, %{"id" => id, "manga" => manga_params}) do
    manga = Mangas.get_manga!(id)
    page_uploads = manga_params["page_files"]

    case Mangas.update_manga(manga, normalize_manga_params(manga_params, manga.files)) do
      {:ok, manga} ->
        case persist_page_uploads(manga, page_uploads) do
          {:ok, _manga} ->
            conn
            |> put_flash(:info, gettext("Manga updated successfully."))
            |> redirect(to: ~p"/admin")

          {:error, changeset} ->
            conn
            |> put_flash(:error, gettext("Please review the manga details."))
            |> render_manga_form(changeset,
              status: :unprocessable_entity,
              manga: manga,
              page_title: gettext("Edit manga"),
              page_description:
                gettext("Update metadata or replace the current image pages with a new folder."),
              form_action: ~p"/admin/mangas/#{manga}",
              form_method: "put",
              submit_label: gettext("Save changes")
            )
        end

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the manga details."))
        |> render_manga_form(changeset,
          status: :unprocessable_entity,
          manga: manga,
          page_title: gettext("Edit manga"),
          page_description:
            gettext("Update metadata or replace the current image pages with a new folder."),
          form_action: ~p"/admin/mangas/#{manga}",
          form_method: "put",
          submit_label: gettext("Save changes")
        )
    end
  end

  def delete_manga(conn, %{"id" => id}) do
    manga = Mangas.get_manga!(id)
    {:ok, _manga} = Mangas.delete_manga(manga)

    conn
    |> put_flash(:info, gettext("Manga deleted successfully."))
    |> redirect(to: ~p"/admin")
  end

  defp render_manga_form(conn, changeset, opts) do
    status = Keyword.get(opts, :status, :ok)

    conn
    |> put_status(status)
    |> render(:new_manga,
      form: to_form(changeset),
      manga_fields: MangaFields.grouped_manga_fields(),
      manga: Keyword.get(opts, :manga),
      page_title: Keyword.fetch!(opts, :page_title),
      page_description: Keyword.fetch!(opts, :page_description),
      form_action: Keyword.fetch!(opts, :form_action),
      form_method: Keyword.fetch!(opts, :form_method),
      submit_label: Keyword.fetch!(opts, :submit_label)
    )
  end

  defp render_manga_fields(conn, changeset, status \\ :ok) do
    conn
    |> put_status(status)
    |> render(:manga_fields,
      form: to_form(changeset),
      fields: MangaFields.list_manga_fields(),
      kinds: MangaFields.kinds()
    )
  end

  defp previous_page(1), do: nil
  defp previous_page(page_number), do: page_number - 1

  defp next_page(page_number, page_count) when page_number == page_count, do: nil
  defp next_page(page_number, _page_count), do: page_number + 1

  defp normalize_manga_field_params(%{"kind" => "tag", "gender" => gender} = params)
       when gender in ["female", "male"] do
    name = tag_base_name(params["name"])

    params
    |> Map.put("name", if(name == "", do: "", else: "#{gender}:#{name}"))
    |> Map.delete("gender")
  end

  defp normalize_manga_field_params(params), do: Map.delete(params, "gender")

  defp tag_base_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.split(":", parts: 2)
    |> List.last()
    |> String.trim()
  end

  defp tag_base_name(_name), do: ""

  defp normalize_manga_params(params, existing_files \\ nil) do
    params =
      if is_list(existing_files) do
        Map.put(params, "files", existing_files)
      else
        Map.put_new(params, "files", [])
      end

    params = Map.delete(params, "page_files")

    Enum.reduce(~w(artists tags files parodys characters), params, fn key, normalized_params ->
      Map.update(normalized_params, key, [], &split_collection/1)
    end)
  end

  defp put_folder_metadata(params) do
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

      series_values =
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
      |> put_collection_if_blank("artists", artist_values)
      |> put_single_value_if_blank("circle", circle_values)
      |> put_single_value_if_blank("type", type_values)
      |> put_collection_if_blank("parodys", series_values)
      |> put_collection_if_blank("characters", character_values)
      |> put_collection_if_blank("tags", tag_values)
      |> put_single_value_if_blank("language", language_values)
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

  defp info_upload_text(%Plug.Upload{filename: filename, path: path}) when is_binary(filename) do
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
    |> String.split(~r/[\/\\]/u, trim: true)
    |> case do
      [folder, _file | _rest] -> folder
      _filename_only -> nil
    end
  end

  defp upload_folder_name(_upload), do: nil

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

  defp persist_page_uploads(%Manga{} = manga, uploads) do
    case store_page_uploads(uploads, manga.id) do
      [] -> {:ok, manga}
      uploaded_files -> Mangas.update_manga(manga, %{files: uploaded_files})
    end
  end

  defp store_page_uploads(nil, _manga_id), do: []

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

  defp store_page_upload({%Plug.Upload{} = upload, index}, manga_dir) do
    filename = page_filename(upload.filename, index)

    File.cp!(upload.path, Path.join(manga_dir, filename))

    "/uploads/mangas/#{Path.basename(manga_dir)}/#{filename}"
  end

  defp upload_dir do
    Application.get_env(:hitofak, :manga_upload_dir, default_upload_dir())
  end

  defp default_upload_dir do
    :hitofak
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

  defp gallery_page_number(page, files) do
    page_count = gallery_page_count(files)

    case Integer.parse(to_string(page || "1")) do
      {page_number, ""} when page_number >= 1 ->
        min(page_number, page_count)

      _invalid_page ->
        1
    end
  end

  defp gallery_page_count([]), do: 1

  defp gallery_page_count(files) do
    page_count = length(files)

    div(page_count + @manga_gallery_page_size - 1, @manga_gallery_page_size)
  end

  defp gallery_files(files, page_number) do
    offset = (page_number - 1) * @manga_gallery_page_size

    files
    |> Enum.with_index(1)
    |> Enum.slice(offset, @manga_gallery_page_size)
  end

  defp next_gallery_page(page_number, page_count) when page_number < page_count do
    page_number + 1
  end

  defp next_gallery_page(_page_number, _page_count), do: nil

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
end
