defmodule MangalixirWeb.MetadataIdentifyLiveTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.AccountsFixtures
  import Mangalixir.DataCase, only: [stub_metadata_providers: 1]
  import Phoenix.LiveViewTest

  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Repo

  setup do
    {:ok, manga} =
      Mangas.create_manga(%{title: "Neon Tide", artists: ["mina_fox"]}, %{
        metadata_provider: "folder",
        metadata_status: "unmatched"
      })

    %{manga: manga, admin_conn: log_in_user(build_conn(), admin_user_fixture())}
  end

  defp stub_galleries(title) do
    stub_metadata_providers(fn
      %{host: "e-hentai.org"} = conn ->
        Plug.Conn.send_resp(conn, 200, ~s(<a href="https://e-hentai.org/g/7/abcdef0123/">))

      %{host: "api.e-hentai.org"} = conn ->
        Req.Test.json(conn, %{
          "gmetadata" => [
            %{
              "gid" => 7,
              "token" => "abcdef0123",
              "title" => title,
              "filecount" => "12",
              "tags" => ["artist:mina fox", "female:glasses"]
            }
          ]
        })
    end)
  end

  test "sends visitors who are not admins away", %{conn: conn, manga: manga} do
    assert {:error, {:redirect, %{to: "/users/log-in"}}} =
             live(conn, ~p"/admin/mangas/#{manga.id}/identify")

    user_conn = log_in_user(build_conn(), user_fixture())

    assert {:error, {:redirect, %{to: "/"}}} =
             live(user_conn, ~p"/admin/mangas/#{manga.id}/identify")
  end

  test "searches a site and applies the picked result", %{admin_conn: conn, manga: manga} do
    stub_galleries("[Mina Fox] Neon Tide (Original) [English]")
    {:ok, view, _html} = live(conn, ~p"/admin/mangas/#{manga.id}/identify")

    assert has_element?(view, "#identify-status[data-status='unmatched']")
    assert has_element?(view, "#identify-title[value='Neon Tide']")

    view
    |> form("#identify-form", identify: %{provider: "ehentai"})
    |> render_submit()

    render_async(view)
    assert has_element?(view, "#identify-results li", "Neon Tide")

    assert {:error, {:live_redirect, %{to: to}}} =
             view
             |> element("#identify-apply-ehentai-0")
             |> render_click()

    assert to == ~p"/admin/mangas/#{manga.id}/edit"

    assert %Manga{
             metadata_status: "matched",
             metadata_provider: "ehentai",
             tags: ["female:glasses"]
           } =
             Repo.get!(Manga, manga.id)
  end

  test "says when the site doesn't answer", %{admin_conn: conn, manga: manga} do
    {:ok, view, _html} = live(conn, ~p"/admin/mangas/#{manga.id}/identify")

    view
    |> form("#identify-form")
    |> render_submit()

    render_async(view)
    assert has_element?(view, "#identify-unavailable")
  end

  test "identifies an original series", %{admin_conn: conn} do
    {:ok, series} = Mangas.create_original_series(%{name: "Naruto", status: "ongoing"})
    {:ok, view, _html} = live(conn, ~p"/admin/original-series/#{series.id}/identify")

    assert has_element?(view, "#identify-provider option[value='anilist']")
    refute has_element?(view, "#identify-provider option[value='ehentai']")
  end

  test "shows and applies the alternative names of a series", %{admin_conn: conn} do
    stub_metadata_providers(fn
      %{host: "graphql.anilist.co"} = conn ->
        Req.Test.json(conn, %{
          "data" => %{
            "Page" => %{
              "media" => [
                %{
                  "id" => 98_986,
                  "title" => %{
                    "english" => "Rent-A-Girlfriend",
                    "romaji" => "Kanojo, Okarishimasu",
                    "native" => "彼女、お借りします"
                  },
                  "synonyms" => ["Kanokari"],
                  "status" => "RELEASING"
                }
              ]
            }
          }
        })

      conn ->
        Plug.Conn.send_resp(conn, 503, "")
    end)

    {:ok, series} = Mangas.create_original_series(%{name: "rent-a-girlfriend"})
    {:ok, view, _html} = live(conn, ~p"/admin/original-series/#{series.id}/identify")

    view
    |> form("#identify-form", identify: %{provider: "anilist"})
    |> render_submit()

    render_async(view)

    assert has_element?(
             view,
             "#identify-results [id$='-alternative-names']",
             "Kanojo, Okarishimasu"
           )

    assert {:error, {:live_redirect, _redirect}} =
             view
             |> element("#identify-apply-anilist-0")
             |> render_click()

    assert Mangas.get_original_series!(series.id).alternative_names == [
             "kanojo,_okarishimasu",
             "彼女、お借りします",
             "kanokari"
           ]
  end

  test "is linked from the edit pages", %{admin_conn: conn, manga: manga} do
    {:ok, series} = Mangas.create_original_series(%{name: "Naruto", status: "ongoing"})

    assert conn |> get(~p"/admin/mangas/#{manga.id}/edit") |> html_response(200) =~
             "identify-manga-link"

    assert conn |> get(~p"/admin/original-series/#{series.id}/edit") |> html_response(200) =~
             "identify-original-series-link"
  end
end
