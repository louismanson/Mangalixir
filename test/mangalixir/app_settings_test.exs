defmodule Mangalixir.AppSettingsTest do
  use Mangalixir.DataCase, async: true

  alias Mangalixir.AppSettings
  alias Mangalixir.AppSettings.AppSetting
  alias Mangalixir.Library
  alias Mangalixir.Repo
  alias MangalixirWeb.Locale

  describe "get_settings/0" do
    test "returns the defaults before the first save" do
      assert %AppSetting{
               adult_mode: false,
               adult_logo: false,
               show_adult_alert: true,
               adult_alert_fallback_url: "https://www.google.com",
               blacklisted_tags: [],
               default_language: "en",
               default_theme: "system",
               public_library: true,
               show_continue_reading: true,
               show_series: true,
               show_parodies: true,
               mangas_per_page: 60,
               reader_direction: "rtl",
               reader_page_mode: "single",
               upload_path: upload_path
             } = AppSettings.get_settings()

      assert upload_path == Library.default_root()
    end
  end

  describe "update_settings/1" do
    test "persists every setting" do
      attrs = %{
        adult_mode: true,
        adult_logo: true,
        show_adult_alert: false,
        adult_alert_fallback_url: "https://example.com/safe",
        blacklisted_tags: ["gore"],
        default_language: "es",
        default_theme: "dark",
        public_library: false,
        show_continue_reading: false,
        show_series: false,
        show_parodies: false,
        mangas_per_page: 24,
        reader_direction: "ltr",
        reader_page_mode: "double",
        upload_path: tmp_folder!()
      }

      assert {:ok, _app_setting} = AppSettings.update_settings(attrs)

      saved = AppSettings.get_settings()
      assert Map.take(saved, Map.keys(attrs)) == attrs
    end

    test "keeps a single row across saves" do
      assert {:ok, _app_setting} = AppSettings.update_settings(%{adult_mode: true})
      assert {:ok, _app_setting} = AppSettings.update_settings(%{show_series: false})

      assert Repo.aggregate(AppSetting, :count) == 1
      assert %AppSetting{adult_mode: true, show_series: false} = AppSettings.get_settings()
    end

    test "normalizes blacklisted tags like catalog names" do
      assert {:ok, %AppSetting{blacklisted_tags: ["female:big_glasses", "gore"]}} =
               AppSettings.update_settings(%{
                 blacklisted_tags: ["", " Female : Big Glasses ", "gore", "GORE"]
               })
    end

    test "clears blacklisted tags" do
      assert {:ok, _app_setting} = AppSettings.update_settings(%{blacklisted_tags: ["gore"]})

      assert {:ok, %AppSetting{blacklisted_tags: []}} =
               AppSettings.update_settings(%{blacklisted_tags: [""]})
    end

    test "rejects a language or theme the app doesn't have" do
      assert {:error, changeset} =
               AppSettings.update_settings(%{default_language: "fr", default_theme: "sepia"})

      assert %{default_language: [_error], default_theme: [_other_error]} = errors_on(changeset)
    end

    test "rejects a reader direction or page layout the reader doesn't have" do
      assert {:error, changeset} =
               AppSettings.update_settings(%{
                 reader_direction: "vertical",
                 reader_page_mode: "triple"
               })

      assert %{reader_direction: [_error], reader_page_mode: [_other_error]} =
               errors_on(changeset)
    end

    test "accepts mangas per page only between 1 and 200" do
      for mangas_per_page <- [1, 200] do
        assert {:ok, %AppSetting{mangas_per_page: ^mangas_per_page}} =
                 AppSettings.update_settings(%{mangas_per_page: mangas_per_page})
      end

      for mangas_per_page <- [0, 201, "many", ""] do
        assert {:error, changeset} =
                 AppSettings.update_settings(%{mangas_per_page: mangas_per_page})

        assert %{mangas_per_page: [_error]} = errors_on(changeset)
      end
    end

    test "rejects a blank upload path instead of restoring the default" do
      for path <- ["", "   ", nil] do
        assert {:error, changeset} = AppSettings.update_settings(%{upload_path: path})

        assert %{upload_path: ["can't be blank"]} = errors_on(changeset)
      end
    end

    test "adds https to a fallback address without a scheme" do
      assert {:ok, %AppSetting{adult_alert_fallback_url: "https://duckduckgo.com"}} =
               AppSettings.update_settings(%{adult_alert_fallback_url: "  duckduckgo.com "})

      assert {:ok, %AppSetting{adult_alert_fallback_url: "http://example.com"}} =
               AppSettings.update_settings(%{adult_alert_fallback_url: "http://example.com"})
    end

    test "rejects a fallback address that isn't a web address" do
      assert {:error, changeset} = AppSettings.update_settings(%{adult_alert_fallback_url: ""})
      assert %{adult_alert_fallback_url: ["can't be blank"]} = errors_on(changeset)

      for url <- ["not a url", "javascript:alert(1)", "ftp://example.com"] do
        assert {:error, changeset} = AppSettings.update_settings(%{adult_alert_fallback_url: url})

        assert %{adult_alert_fallback_url: ["must be a valid web address"]} =
                 errors_on(changeset)
      end
    end

    test "rejects missing blacklisted tags" do
      assert {:error, changeset} = AppSettings.update_settings(%{blacklisted_tags: nil})

      assert %{blacklisted_tags: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects upload paths that climb out of a directory or hold a null byte" do
      for path <- ["../secrets", "/srv/../etc", "/srv/man\0gas"] do
        assert {:error, changeset} = AppSettings.update_settings(%{upload_path: path})

        assert %{upload_path: ["must be a valid path without parent directories"]} =
                 errors_on(changeset)
      end
    end
  end

  describe "update_settings/1 with another library folder" do
    test "rejects a relative or missing folder and saves nothing" do
      missing = Path.join(System.tmp_dir!(), "mangalixir-missing-#{System.unique_integer()}")

      for {path, message} <- [
            {"mangas", "must be an absolute path"},
            {missing, "must be an existing folder"}
          ] do
        assert {:error, changeset} =
                 AppSettings.update_settings(%{adult_mode: true, upload_path: path})

        assert %{upload_path: [^message]} = errors_on(changeset)
      end

      assert %AppSetting{adult_mode: false} = AppSettings.get_settings()
    end

    test "moves the library to the new folder" do
      from = tmp_folder!()
      to = tmp_folder!()
      assert {:ok, _app_setting} = AppSettings.update_settings(%{upload_path: from})

      File.mkdir_p!(Path.join(from, "mangas/7"))
      File.write!(Path.join(from, "mangas/7/0001.png"), "page")
      File.mkdir_p!(Path.join(from, "series"))
      File.write!(Path.join(from, "series/cover.png"), "cover")

      assert {:ok, %AppSetting{upload_path: ^to}} =
               AppSettings.update_settings(%{upload_path: to})

      assert Library.root() == to
      assert File.read!(Path.join(to, "mangas/7/0001.png")) == "page"
      assert File.read!(Path.join(to, "series/cover.png")) == "cover"
      refute File.exists?(Path.join(from, "mangas"))
    end

    test "refuses a folder that already holds a library and moves nothing" do
      from = tmp_folder!()
      to = tmp_folder!()
      assert {:ok, _app_setting} = AppSettings.update_settings(%{upload_path: from})

      File.mkdir_p!(Path.join(from, "mangas/7"))
      File.mkdir_p!(Path.join(to, "mangas/7"))
      File.write!(Path.join(to, "mangas/7/0001.png"), "other page")

      assert {:error, changeset} = AppSettings.update_settings(%{upload_path: to})
      assert %{upload_path: ["already holds a library"]} = errors_on(changeset)

      assert Library.root() == from
      assert File.dir?(Path.join(from, "mangas/7"))
    end
  end

  test "offers the same languages as the locale switcher" do
    assert AppSettings.languages() == Enum.map(Locale.locales(), &elem(&1, 0))
  end

  defp tmp_folder! do
    path =
      Path.join(System.tmp_dir!(), "mangalixir-library-#{System.unique_integer([:positive])}")

    File.mkdir_p!(path)
    on_exit(fn -> File.rm_rf!(path) end)
    path
  end
end
