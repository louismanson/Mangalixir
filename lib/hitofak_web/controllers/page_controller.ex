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
    case Mangas.create_manga(normalize_manga_params(manga_params)) do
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

    case Mangas.update_manga(manga, normalize_manga_params(manga_params, manga.files)) do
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
    uploaded_files = store_page_uploads(params["page_files"])

    params =
      params
      |> put_manga_files(uploaded_files, existing_files)
      |> Map.delete("page_files")

    Enum.reduce(~w(artists tags files parodys characters), params, fn key, normalized_params ->
      Map.update(normalized_params, key, [], &split_collection/1)
    end)
  end

  defp store_page_uploads(nil), do: []

  defp store_page_uploads(uploads) when is_list(uploads) do
    image_uploads =
      uploads
      |> Enum.filter(&image_upload?/1)
      |> Enum.sort_by(&String.downcase(&1.filename || ""))

    if image_uploads == [] do
      []
    else
      upload_dir = upload_dir()
      manga_dir = unique_manga_dir(upload_dir)

      File.mkdir_p!(manga_dir)

      image_uploads
      |> Enum.with_index(1)
      |> Enum.map(&store_page_upload(&1, manga_dir))
    end
  end

  defp store_page_uploads(upload), do: store_page_uploads([upload])

  defp put_manga_files(params, [], existing_files) when is_list(existing_files) do
    Map.put(params, "files", existing_files)
  end

  defp put_manga_files(params, uploaded_files, _existing_files) do
    Map.put(params, "files", uploaded_files)
  end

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

  defp unique_manga_dir(upload_dir) do
    unique_id = System.unique_integer([:positive, :monotonic])

    Path.join(upload_dir, Integer.to_string(unique_id))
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
