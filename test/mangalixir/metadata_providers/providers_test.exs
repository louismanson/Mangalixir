defmodule Mangalixir.MetadataProvidersProvidersTest do
  use ExUnit.Case, async: true

  alias Mangalixir.MetadataProviders.AniList
  alias Mangalixir.MetadataProviders.Bangumi
  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.EHentai
  alias Mangalixir.MetadataProviders.HTTP
  alias Mangalixir.MetadataProviders.MangaDex
  alias Mangalixir.MetadataProviders.Nhentai

  @query %{title: "Neon Tide", artists: ["mina_fox"]}

  defp stub(fun), do: Req.Test.stub(HTTP, fun)

  defp json_body(conn) do
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    Jason.decode!(body)
  end

  describe "E-Hentai" do
    test "searches with the artist and reads the galleries from the API" do
      test_pid = self()

      stub(fn
        %{host: "e-hentai.org"} = conn ->
          send(test_pid, {:search, conn.query_params["f_search"]})

          Plug.Conn.send_resp(conn, 200, """
          <a href="https://e-hentai.org/g/123/abcdef0123/">one</a>
          <a href="https://e-hentai.org/g/123/abcdef0123/">again</a>
          <a href="https://e-hentai.org/g/456/0123456789/">two</a>
          """)

        %{host: "api.e-hentai.org"} = conn ->
          send(test_pid, {:gdata, json_body(conn)})

          Req.Test.json(conn, %{
            "gmetadata" => [
              %{
                "gid" => 123,
                "token" => "abcdef0123",
                "title" => "[Mina Circle (Mina Fox)] Neon Tide &amp; Sea (Original) [English]",
                "title_jpn" => "[ミナサークル] ネオンタイド",
                "category" => "Doujinshi",
                "thumb" => "https://ehgt.org/thumb.jpg",
                "filecount" => "24",
                "posted" => "1700000000",
                "tags" => [
                  "artist:mina fox",
                  "group:mina circle",
                  "parody:original",
                  "character:sea witch",
                  "language:english",
                  "language:translated",
                  "female:glasses",
                  "other:full color"
                ]
              },
              %{"gid" => 456, "error" => "Key missing, or incorrect key provided."}
            ]
          })
      end)

      assert {:ok, [%Candidate{} = gallery]} = EHentai.search(@query)

      assert_received {:search, ~s(Neon Tide artist:"mina fox$")}

      assert_received {:gdata,
                       %{
                         "method" => "gdata",
                         "gidlist" => [[123, "abcdef0123"], [456, "0123456789"]]
                       }}

      assert gallery.id == "123/abcdef0123"
      assert gallery.url == "https://e-hentai.org/g/123/abcdef0123/"
      assert gallery.title =~ "Neon Tide & Sea"
      assert gallery.pages == 24
      assert gallery.year == 2023
      assert gallery.artists == ["mina fox"]

      assert gallery.metadata == %{
               title: "Neon Tide & Sea",
               alternative_title: "ネオンタイド",
               artists: ["mina fox"],
               groups: ["mina circle"],
               series: ["original"],
               characters: ["sea witch"],
               language: ["english"],
               tags: ["female:glasses", "other:full color"],
               types: ["Doujinshi"]
             }
    end

    test "searches the title alone when the artist gives nothing" do
      test_pid = self()

      stub(fn %{host: "e-hentai.org"} = conn ->
        send(test_pid, {:search, conn.query_params["f_search"]})
        Plug.Conn.send_resp(conn, 200, "No hits found")
      end)

      assert EHentai.search(@query) == {:ok, []}
      assert_received {:search, ~s(Neon Tide artist:"mina fox$")}
      assert_received {:search, "Neon Tide"}
    end

    test "is unavailable when the site refuses" do
      stub(&Plug.Conn.send_resp(&1, 403, "banned"))

      assert EHentai.search(@query) == {:error, :unavailable}
    end
  end

  describe "nhentai" do
    test "maps the typed tags" do
      stub(fn conn ->
        Req.Test.json(conn, %{
          "result" => [
            %{
              "id" => 177_013,
              "media_id" => "987",
              "title" => %{
                "english" => "Neon Tide",
                "japanese" => "ネオンタイド",
                "pretty" => "Neon Tide"
              },
              "images" => %{"cover" => %{"t" => "p"}},
              "num_pages" => 20,
              "upload_date" => 1_700_000_000,
              "tags" => [
                %{"type" => "artist", "name" => "mina fox"},
                %{"type" => "group", "name" => "mina circle"},
                %{"type" => "parody", "name" => "sea saga"},
                %{"type" => "character", "name" => "sea witch"},
                %{"type" => "language", "name" => "translated"},
                %{"type" => "language", "name" => "english"},
                %{"type" => "category", "name" => "doujinshi"},
                %{"type" => "tag", "name" => "glasses"}
              ]
            }
          ]
        })
      end)

      assert {:ok, [gallery]} = Nhentai.search(@query)

      assert gallery.id == "177013"
      assert gallery.cover_url == "https://t.nhentai.net/galleries/987/cover.png"

      assert gallery.metadata == %{
               title: "Neon Tide",
               alternative_title: "ネオンタイド",
               artists: ["mina fox"],
               groups: ["mina circle"],
               series: ["sea saga"],
               characters: ["sea witch"],
               language: ["english"],
               tags: ["glasses"],
               types: ["doujinshi"]
             }
    end

    test "is unavailable behind a bot check" do
      stub(&Plug.Conn.send_resp(&1, 200, "<html><title>Just a moment...</title></html>"))

      assert Nhentai.search(@query) == {:error, :unavailable}
    end
  end

  describe "AniList" do
    test "reads the titles, synopsis, status, authors and cover" do
      stub(fn conn ->
        assert %{"variables" => %{"search" => "Naruto"}} = json_body(conn)

        Req.Test.json(conn, %{
          "data" => %{
            "Page" => %{
              "media" => [
                %{
                  "id" => 30_011,
                  "siteUrl" => "https://anilist.co/manga/30011",
                  "title" => %{"romaji" => "NARUTO", "english" => "Naruto", "native" => "ナルト"},
                  "synonyms" => ["Naruto Uzumaki"],
                  "description" => "A ninja.<br><br>He wants to be <i>Hokage</i>.",
                  "status" => "FINISHED",
                  "startDate" => %{"year" => 1999},
                  "coverImage" => %{"extraLarge" => "https://img.anili.st/naruto.jpg"},
                  "staff" => %{
                    "edges" => [
                      %{
                        "role" => "Story & Art",
                        "node" => %{"name" => %{"full" => "Masashi Kishimoto"}}
                      },
                      %{"role" => "Assistant", "node" => %{"name" => %{"full" => "Someone Else"}}}
                    ]
                  }
                }
              ]
            }
          }
        })
      end)

      assert {:ok, [series]} = AniList.search(%{title: "Naruto", artists: []})

      assert series.alternative_titles == ["NARUTO", "ナルト", "Naruto Uzumaki"]
      assert series.artists == ["Masashi Kishimoto"]

      assert series.metadata == %{
               display_title: "Naruto",
               author: "Masashi Kishimoto",
               description: "A ninja.\n\nHe wants to be Hokage.",
               status: "finished",
               cover_url: "https://img.anili.st/naruto.jpg",
               alternative_names: ["Naruto", "NARUTO", "ナルト", "Naruto Uzumaki"]
             }
    end
  end

  describe "MangaDex" do
    test "reads the localized title, authors and cover file" do
      stub(fn conn ->
        assert conn.query_params["title"] == "Naruto"
        assert conn.query_string =~ "includes%5B%5D=cover_art"

        Req.Test.json(conn, %{
          "data" => [
            %{
              "id" => "abc-123",
              "attributes" => %{
                "title" => %{"en" => "Naruto"},
                "altTitles" => [%{"ja" => "ナルト"}, %{"ja-ro" => "Naruto"}, %{"ru" => "Наруто"}],
                "description" => %{"en" => "A [b]ninja[/b]."},
                "status" => "completed",
                "year" => 1999
              },
              "relationships" => [
                %{"type" => "author", "attributes" => %{"name" => "Kishimoto Masashi"}},
                %{"type" => "artist", "attributes" => %{"name" => "Kishimoto Masashi"}},
                %{"type" => "cover_art", "attributes" => %{"fileName" => "cover.jpg"}}
              ]
            }
          ]
        })
      end)

      assert {:ok, [series]} = MangaDex.search(%{title: "Naruto", artists: []})

      assert series.thumbnail_url == nil
      assert series.alternative_titles == ["ナルト", "Наруто"]

      assert series.metadata == %{
               display_title: "Naruto",
               author: "Kishimoto Masashi",
               description: "A ninja.",
               status: "finished",
               cover_url: "https://uploads.mangadex.org/covers/abc-123/cover.jpg",
               alternative_names: ["Naruto", "ナルト"]
             }
    end
  end

  describe "Bangumi" do
    test "searches books and reads the author from the infobox" do
      stub(fn conn ->
        assert %{"keyword" => "Naruto", "filter" => %{"type" => [1]}} = json_body(conn)

        Req.Test.json(conn, %{
          "data" => [
            %{
              "id" => 8,
              "name" => "NARUTO -ナルト-",
              "name_cn" => "火影忍者",
              "summary" => "忍者。",
              "date" => "1999-09-21",
              "images" => %{
                "large" => "https://lain.bgm.tv/l.jpg",
                "common" => "https://lain.bgm.tv/c.jpg"
              },
              "infobox" => [
                %{"key" => "作者", "value" => "岸本斉史"},
                %{"key" => "别名", "value" => [%{"v" => "Naruto"}]}
              ]
            }
          ]
        })
      end)

      assert {:ok, [series]} = Bangumi.search(%{title: "Naruto", artists: []})

      assert series.title == "火影忍者"
      assert series.alternative_titles == ["NARUTO -ナルト-"]
      assert series.year == 1999
      assert series.thumbnail_url == "https://lain.bgm.tv/c.jpg"
      assert series.metadata.author == "岸本斉史"
      assert series.metadata.status == nil
      assert series.metadata.alternative_names == ["NARUTO -ナルト-", "火影忍者"]
    end
  end
end
