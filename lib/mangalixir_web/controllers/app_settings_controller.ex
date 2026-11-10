defmodule MangalixirWeb.AppSettingsController do
  use MangalixirWeb, :controller

  import Phoenix.Component, only: [to_form: 1]

  alias Mangalixir.AppSettings
  alias Mangalixir.Library
  alias Mangalixir.MangaFields

  def edit(conn, _params) do
    AppSettings.get_settings()
    |> AppSettings.change_settings()
    |> then(&render_edit(conn, &1))
  end

  def update(conn, %{"app_setting" => app_setting_params}) do
    case AppSettings.update_settings(app_setting_params) do
      {:ok, _app_setting} ->
        conn
        |> put_flash(:info, gettext("Settings saved."))
        |> redirect(to: ~p"/admin/settings")

      {:error, changeset} ->
        conn
        |> put_flash(:error, gettext("Please review the settings."))
        |> put_status(:unprocessable_entity)
        |> render_edit(changeset)
    end
  end

  defp render_edit(conn, changeset) do
    render(conn, :edit,
      form: to_form(changeset),
      catalog_tags: Enum.map(MangaFields.list_manga_fields("tag"), & &1.name),
      library_locked: Library.locked?(),
      library_root: Library.root()
    )
  end
end
