defmodule MangalixirWeb.LockedLibraryTest do
  # LIBRARY_PATH lives in the application env, which every test shares.
  use MangalixirWeb.ConnCase, async: false

  alias Mangalixir.AppSettings
  alias Mangalixir.Library

  import Mangalixir.AccountsFixtures

  setup do
    locked = tmp_folder!()
    Application.put_env(:mangalixir, :library_path_override, locked)
    on_exit(fn -> Application.delete_env(:mangalixir, :library_path_override) end)

    %{conn: log_in_user(build_conn(), admin_user_fixture()), locked: locked}
  end

  test "the library is the LIBRARY_PATH folder", %{locked: locked} do
    assert Library.locked?()
    assert Library.root() == locked
  end

  test "the settings show the folder without letting it change", %{conn: conn, locked: locked} do
    html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

    assert html
           |> LazyHTML.query(~s(#app_setting_upload_path[readonly][value="#{locked}"]))
           |> Enum.count() == 1
  end

  test "saving ignores a posted folder and moves nothing", %{conn: conn, locked: locked} do
    File.mkdir_p!(Path.join(locked, "mangas/7"))
    other = tmp_folder!()

    conn =
      put(conn, ~p"/admin/settings", %{app_setting: %{adult_mode: "true", upload_path: other}})

    assert redirected_to(conn) == ~p"/admin/settings"
    assert %{adult_mode: true, upload_path: upload_path} = AppSettings.get_settings()
    assert upload_path != other
    assert Library.root() == locked
    assert File.dir?(Path.join(locked, "mangas/7"))
    refute File.exists?(Path.join(other, "mangas"))
  end

  defp tmp_folder! do
    path =
      Path.join(System.tmp_dir!(), "mangalixir-library-#{System.unique_integer([:positive])}")

    File.mkdir_p!(path)
    on_exit(fn -> File.rm_rf!(path) end)
    path
  end
end
