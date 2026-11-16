defmodule Mangalixir.MetadataProvidersTest do
  use Mangalixir.DataCase

  alias Mangalixir.AppSettings
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries
  alias Mangalixir.MetadataProviders

  setup do
    library_dir =
      System.tmp_dir!()
      |> Path.join("mangalixir-metadata-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library_dir)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    %{library: library_dir}
  end

  defp folder_manga!(attrs \\ %{}) do
    {:ok, manga} =
      %{title: "Neon Tide", artists: ["mina_fox"]}
      |> Map.merge(attrs)
      |> Mangas.create_manga(%{metadata_provider: "folder", metadata_status: "pending"})

    manga
  end

  defp gallery(title, tags) do
    %{
      "gid" => 1,
      "token" => "abcdef0123",
      "title" => title,
      "category" => "Doujinshi",
      "filecount" => "3",
      "tags" => tags
    }
  end

  # E-Hentai answers with `galleries`; every other provider is unavailable.
  defp stub_ehentai(galleries) do
    stub_metadata_providers(fn
      %{host: "e-hentai.org"} = conn ->
        Plug.Conn.send_resp(conn, 200, ~s(<a href="https://e-hentai.org/g/1/abcdef0123/">))

      %{host: "api.e-hentai.org"} = conn ->
        Req.Test.json(conn, %{"gmetadata" => galleries})

      conn ->
        Plug.Conn.send_resp(conn, 503, "")
    end)
  end

  describe "run_fetch/2 for a manga" do
    test "fills the blank fields from a sure match and keeps the rest" do
      manga = folder_manga!(%{characters: ["kept_character"]})

      stub_ehentai([
        gallery("[Mina Fox] Neon Tide [English]", [
          "artist:mina fox",
          "group:mina circle",
          "parody:sea saga",
          "character:sea witch",
          "language:english",
          "female:glasses"
        ])
      ])

      assert MetadataProviders.run_fetch(:manga, manga.id) == :ok
      manga = Repo.get!(Manga, manga.id)

      assert manga.metadata_status == "matched"
      assert manga.metadata_provider == "ehentai"
      assert manga.metadata_provider_id == "1/abcdef0123"
      assert manga.metadata_checked_at
      assert manga.title == "Neon Tide"
      assert manga.artists == ["mina_fox"]
      assert manga.characters == ["kept_character"]
      assert manga.series == ["sea_saga"]
      assert manga.tags == ["female:glasses"]
      assert manga.language == "english"
      assert manga.type == "doujinshi"
      assert manga.circle == "mina_circle"
    end

    test "leaves the manga unmatched without a sure match" do
      manga = folder_manga!()
      stub_ehentai([gallery("Moon Drift", [])])

      MetadataProviders.run_fetch(:manga, manga.id)

      assert %Manga{metadata_status: "unmatched", tags: []} = Repo.get!(Manga, manga.id)
    end

    test "marks the manga unavailable when no provider answers" do
      manga = folder_manga!()

      MetadataProviders.run_fetch(:manga, manga.id)

      assert %Manga{metadata_status: "unavailable"} = Repo.get!(Manga, manga.id)
    end

    test "does nothing while the lookup is off" do
      {:ok, _settings} = AppSettings.update_settings(%{metadata_fetch_enabled: false})
      manga = folder_manga!()

      MetadataProviders.run_fetch(:manga, manga.id)

      assert %Manga{metadata_status: "pending"} = Repo.get!(Manga, manga.id)
    end

    test "only asks the providers the settings keep" do
      {:ok, _settings} = AppSettings.update_settings(%{metadata_providers: ["nhentai"]})
      manga = folder_manga!()
      stub_ehentai([gallery("Neon Tide", [])])

      MetadataProviders.run_fetch(:manga, manga.id)

      assert %Manga{metadata_status: "unavailable"} = Repo.get!(Manga, manga.id)
    end
  end

  describe "run_fetch/2 for a series" do
    setup do
      stub_metadata_providers(fn
        %{host: "graphql.anilist.co"} = conn ->
          Req.Test.json(conn, %{
            "data" => %{
              "Page" => %{
                "media" => [
                  %{
                    "id" => 1,
                    "title" => %{"english" => "Naruto", "romaji" => "NARUTO"},
                    "synonyms" => ["Naruto Shippuden"],
                    "description" => "A ninja.",
                    "status" => "FINISHED",
                    "coverImage" => %{"extraLarge" => "https://img.anili.st/cover.png"},
                    "staff" => %{
                      "edges" => [
                        %{
                          "role" => "Story",
                          "node" => %{"name" => %{"full" => "Masashi Kishimoto"}}
                        }
                      ]
                    }
                  }
                ]
              }
            }
          })

        %{host: "img.anili.st"} = conn ->
          Plug.Conn.send_resp(conn, 200, "png bytes")

        conn ->
          Plug.Conn.send_resp(conn, 503, "")
      end)
    end

    test "fills a series the scan created, with its status and a downloaded cover", %{
      library: library
    } do
      {:ok, series, :created} =
        Mangas.get_or_create_original_series(%{name: "Naruto"}, %{metadata_status: "pending"})

      {:ok, chapter} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1
        })

      MetadataProviders.run_fetch(:series, series.id)
      series = Repo.get!(OriginalSeries, series.id)

      assert Repo.get!(Manga, chapter.id).artists == ["masashi_kishimoto"]

      assert series.metadata_status == "matched"
      assert series.metadata_provider == "anilist"
      assert series.description == "A ninja."
      assert series.author == "Masashi Kishimoto"
      assert series.status == "finished"
      assert "/uploads/series/" <> file = series.cover
      assert String.ends_with?(file, ".png")
      assert File.read!(Path.join([library, "series", file])) == "png bytes"
    end

    test "keeps what the admin typed in a series" do
      {:ok, series} =
        Mangas.create_original_series(%{
          name: "Naruto",
          status: "ongoing",
          description: "Typed by the admin."
        })

      MetadataProviders.run_fetch(:series, series.id)
      series = Repo.get!(OriginalSeries, series.id)

      assert series.metadata_status == "matched"
      assert series.description == "Typed by the admin."
      assert series.status == "ongoing"
      assert series.author == "Masashi Kishimoto"
    end

    test "adds the provider titles to the alternative names of a series" do
      {:ok, series} =
        Mangas.create_original_series(%{name: "Naruto", alternative_names: ["typed_name"]})

      MetadataProviders.run_fetch(:series, series.id)
      series = Repo.get!(OriginalSeries, series.id)

      assert series.alternative_names == ["typed_name", "naruto_shippuden"]
    end
  end

  describe "enqueue_pending_fetches/0 and list_unidentified/1" do
    test "looks up what is still waiting and lists what has no match" do
      waiting = folder_manga!()

      {:ok, _matched} =
        Mangas.update_manga_source(folder_manga!(%{title: "Done"}), %{metadata_status: "matched"})

      {:ok, _upload} = Mangas.create_manga(%{title: "Uploaded"})

      assert MetadataProviders.enqueue_pending_fetches() == 1

      assert [%{kind: :manga, id: id, title: "Neon Tide", status: "unavailable"}] =
               MetadataProviders.list_unidentified()

      assert id == waiting.id
      # Looked up in the last day, so it waits for tomorrow.
      assert MetadataProviders.enqueue_pending_fetches() == 0
    end
  end
end
