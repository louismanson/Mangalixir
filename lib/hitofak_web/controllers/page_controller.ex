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

  defp normalize_manga_params(params) do
    Enum.reduce(~w(artists tags files parodys characters), params, fn key, normalized_params ->
      Map.update(normalized_params, key, [], &split_collection/1)
    end)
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
end
