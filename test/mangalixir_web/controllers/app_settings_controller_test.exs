defmodule MangalixirWeb.AppSettingsControllerTest do
  use MangalixirWeb.ConnCase, async: true

  alias Mangalixir.AppSettings
  alias Mangalixir.MangaFields

  import Mangalixir.AccountsFixtures

  defp admin_conn(_context) do
    %{conn: log_in_user(build_conn(), admin_user_fixture())}
  end

  defp query_count(html, selector) do
    html
    |> LazyHTML.query(selector)
    |> Enum.count()
  end

  describe "access" do
    test "sends visitors to log in", %{conn: conn} do
      assert conn |> get(~p"/admin/settings") |> redirected_to() == ~p"/users/log-in"
      assert conn |> put(~p"/admin/settings", %{}) |> redirected_to() == ~p"/users/log-in"
    end

    test "turns away users who aren't admins", %{conn: conn} do
      conn = log_in_user(conn, user_fixture())

      assert conn |> get(~p"/admin/settings") |> redirected_to() == ~p"/"

      assert conn
             |> put(~p"/admin/settings", %{app_setting: %{adult_mode: true}})
             |> redirected_to() == ~p"/"

      assert AppSettings.get_settings().adult_mode == false
    end
  end

  describe "GET /admin/settings" do
    setup :admin_conn

    test "groups the settings in sections", %{conn: conn} do
      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app-settings-content #app_setting_adult_mode") == 1
      assert query_count(html, "#app-settings-content #app_setting_adult_logo") == 1
      assert query_count(html, "#app-settings-content #app_setting_show_adult_alert") == 1

      assert query_count(html, "#app-settings-content #app_setting_adult_alert_fallback_url") ==
               1

      assert query_count(html, "#app-settings-content #app_setting_show_parodies") == 1
      assert query_count(html, "#app-settings-content #app_setting_blacklisted_tags") == 1

      assert query_count(
               html,
               ~s(#app_setting_blacklisted_tags[data-multiselect-creatable="true"])
             ) == 1

      assert query_count(html, "#app-settings-appearance #app_setting_default_language") == 1
      assert query_count(html, "#app-settings-appearance #app_setting_default_theme") == 1
      assert query_count(html, "#app-settings-library #app_setting_public_library") == 1
      assert query_count(html, "#app-settings-library #app_setting_show_continue_reading") == 1
      assert query_count(html, "#app-settings-library #app_setting_show_series") == 1
      assert query_count(html, "#app-settings-library #app_setting_mangas_per_page") == 1
      assert query_count(html, "#app-settings-reader #app_setting_reader_direction") == 1
      assert query_count(html, "#app-settings-reader #app_setting_reader_page_mode") == 1
      assert query_count(html, "#app-settings-storage #app_setting_upload_path") == 1
      assert query_count(html, "#app_setting_upload_path[readonly]") == 0
    end

    test "disables the adult options while adult mode is off", %{conn: conn} do
      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app-settings-adult-options[disabled]") == 1

      for field <- ~w(adult_logo show_adult_alert adult_alert_fallback_url) do
        assert query_count(html, "#app-settings-adult-options #app_setting_#{field}") == 1
      end

      assert query_count(html, "#app-settings-adult-options #app_setting_adult_mode") == 0
      assert query_count(html, "#app-settings-adult-options #app_setting_show_parodies") == 0
    end

    test "previews both logos next to the adult logo switch", %{conn: conn} do
      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app-settings-adult-logo #app_setting_adult_logo") == 1

      assert query_count(
               html,
               ~s(#app-settings-logo-preview-standard img[src="/images/brand/logo.svg"])
             ) == 1

      assert query_count(
               html,
               ~s(#app-settings-logo-preview-cheeky img[src="/images/brand/cheeky/logo.svg"])
             ) == 1
    end

    test "enables the adult options while adult mode is on", %{conn: conn} do
      {:ok, _settings} = AppSettings.update_settings(%{adult_mode: true})

      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app-settings-adult-options") == 1
      assert query_count(html, "#app-settings-adult-options[disabled]") == 0
    end

    test "links the page from the admin sidebar", %{conn: conn} do
      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, ~s(.sidebar a[href="/admin/settings"][aria-current="page"])) == 1
    end

    test "offers catalog tags and keeps blacklisted ones that left the catalog", %{conn: conn} do
      {:ok, _field} = MangaFields.create_manga_field(%{kind: "tag", name: "action"})
      {:ok, _settings} = AppSettings.update_settings(%{blacklisted_tags: ["removed_tag"]})

      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, ~s(#app_setting_blacklisted_tags option[value="action"])) == 1

      assert query_count(
               html,
               ~s(#app_setting_blacklisted_tags option[value="removed_tag"][selected])
             ) == 1
    end
  end

  describe "PUT /admin/settings" do
    setup :admin_conn

    test "adds blacklisted tags typed in that aren't in the catalog", %{conn: conn} do
      conn =
        put(conn, ~p"/admin/settings", %{
          app_setting: %{blacklisted_tags: ["", "Female : Big Glasses", "gore"]}
        })

      assert redirected_to(conn) == ~p"/admin/settings"
      assert AppSettings.get_settings().blacklisted_tags == ["female:big_glasses", "gore"]

      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(
               html,
               ~s(#app_setting_blacklisted_tags option[value="female:big_glasses"][selected])
             ) == 1
    end

    test "saves the settings and shows them again", %{conn: conn} do
      library =
        Path.join(System.tmp_dir!(), "mangalixir-library-#{System.unique_integer([:positive])}")

      File.mkdir_p!(library)
      on_exit(fn -> File.rm_rf!(library) end)

      conn =
        put(conn, ~p"/admin/settings", %{
          app_setting: %{
            adult_mode: "true",
            show_series: "false",
            show_parodies: "false",
            adult_alert_fallback_url: "duckduckgo.com",
            blacklisted_tags: ["", "gore"],
            default_language: "es",
            default_theme: "dark",
            public_library: "false",
            mangas_per_page: "24",
            reader_direction: "ltr",
            reader_page_mode: "double",
            upload_path: library
          }
        })

      assert redirected_to(conn) == ~p"/admin/settings"

      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app_setting_adult_mode[checked]") == 1
      assert query_count(html, "#app_setting_show_series[checked]") == 0
      assert query_count(html, "#app_setting_show_parodies[checked]") == 0

      assert query_count(
               html,
               ~s(#app_setting_adult_alert_fallback_url[value="https://duckduckgo.com"])
             ) == 1

      assert query_count(html, ~s(#app_setting_blacklisted_tags option[selected])) == 1

      assert query_count(html, ~s(#app_setting_default_language option[value="es"][selected])) ==
               1

      assert query_count(html, ~s(#app_setting_default_theme option[value="dark"][selected])) == 1
      assert query_count(html, "#app_setting_public_library[checked]") == 0
      assert query_count(html, ~s(#app_setting_mangas_per_page[value="24"])) == 1

      assert query_count(html, ~s(#app_setting_reader_direction option[value="ltr"][selected])) ==
               1

      assert query_count(
               html,
               ~s(#app_setting_reader_page_mode option[value="double"][selected])
             ) == 1

      assert query_count(html, ~s(#app_setting_upload_path[value="#{library}"])) == 1
    end

    test "saves whether thumbnails are made while importing and scanning", %{conn: conn} do
      conn = put(conn, ~p"/admin/settings", %{app_setting: %{pregenerate_thumbnails: "true"}})

      assert redirected_to(conn) == ~p"/admin/settings"
      assert AppSettings.get_settings().pregenerate_thumbnails

      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app_setting_pregenerate_thumbnails[checked]") == 1
    end

    test "saves the metadata lookup and its sites", %{conn: conn} do
      conn =
        put(conn, ~p"/admin/settings", %{
          app_setting: %{
            metadata_fetch_enabled: "false",
            metadata_providers: ["", "nhentai", "bangumi"]
          }
        })

      assert redirected_to(conn) == ~p"/admin/settings"
      settings = AppSettings.get_settings()

      assert settings.metadata_fetch_enabled == false
      assert settings.metadata_providers == ["nhentai", "bangumi"]

      html = conn |> get(~p"/admin/settings") |> html_response(200) |> LazyHTML.from_fragment()

      assert query_count(html, "#app_setting_metadata_fetch_enabled[checked]") == 0
      assert query_count(html, "#app-settings-metadata-providers-nhentai[checked]") == 1
      assert query_count(html, "#app-settings-metadata-providers-ehentai[checked]") == 0

      conn = put(conn, ~p"/admin/settings", %{app_setting: %{metadata_providers: [""]}})

      assert redirected_to(conn) == ~p"/admin/settings"
      assert AppSettings.get_settings().metadata_providers == []
    end

    test "keeps the adult options when adult mode is turned off", %{conn: conn} do
      {:ok, _settings} =
        AppSettings.update_settings(%{
          adult_mode: true,
          adult_logo: true,
          adult_alert_fallback_url: "https://example.com/safe"
        })

      conn = put(conn, ~p"/admin/settings", %{app_setting: %{adult_mode: "false"}})

      assert redirected_to(conn) == ~p"/admin/settings"

      assert %{
               adult_mode: false,
               adult_logo: true,
               adult_alert_fallback_url: "https://example.com/safe"
             } = AppSettings.get_settings()
    end

    test "disables the adult options again when the form comes back with errors", %{conn: conn} do
      html =
        conn
        |> put(~p"/admin/settings", %{app_setting: %{adult_mode: "true", upload_path: ""}})
        |> html_response(422)
        |> LazyHTML.from_fragment()

      assert query_count(html, "#app-settings-adult-options[disabled]") == 0
    end

    test "shows the errors and saves nothing when a value is invalid", %{conn: conn} do
      html =
        conn
        |> put(~p"/admin/settings", %{app_setting: %{adult_mode: "true", upload_path: ""}})
        |> html_response(422)
        |> LazyHTML.from_fragment()

      assert query_count(html, "#app-settings-storage .field-error") == 1
      assert AppSettings.get_settings().adult_mode == false
    end
  end
end
