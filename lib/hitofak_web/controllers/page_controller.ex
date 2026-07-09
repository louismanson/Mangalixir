defmodule HitoFakWeb.PageController do
  use HitoFakWeb, :controller

  alias HitoFak.MangaFields
  alias HitoFak.MangaFields.MangaField
  alias HitoFak.Mangas
  alias HitoFak.Mangas.Manga

  import Phoenix.Component, only: [to_form: 1]

  def home(conn, _params) do
    mangas = Mangas.list_mangas()

    render(conn, :home, mangas: mangas)
  end

  def show_manga(conn, %{"id" => id}) do
    manga = Mangas.get_manga!(id)

    render(conn, :show_manga, manga: manga)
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
    render(conn, :admin)
  end

  def new_manga(conn, _params) do
    render_manga_form(conn, Mangas.change_manga(%Manga{}))
  end

  def manga_fields(conn, _params) do
    render_manga_fields(conn, MangaFields.change_manga_field(%MangaField{}))
  end

  def create_manga_field(conn, %{"manga_field" => manga_field_params}) do
    case MangaFields.create_manga_field(manga_field_params) do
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

  def create_manga(conn, %{"manga" => manga_params}) do
    case Mangas.create_manga(normalize_manga_params(manga_params)) do
      {:ok, _manga} ->
        conn
        |> put_flash(:info, gettext("Manga loaded successfully."))
        |> redirect(to: ~p"/admin")

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the manga details."))
        |> render_manga_form(changeset, :unprocessable_entity)
    end
  end

  defp render_manga_form(conn, changeset, status \\ :ok) do
    conn
    |> put_status(status)
    |> render(:new_manga,
      form: to_form(changeset),
      manga_fields: MangaFields.grouped_manga_fields()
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

  defp normalize_manga_params(params) do
    params =
      params
      |> Map.put("files", store_page_uploads(params["page_files"]))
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
