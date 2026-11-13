defmodule MangalixirWeb.LibraryScanLiveTest do
  use MangalixirWeb.ConnCase

  import Mangalixir.AccountsFixtures
  import Phoenix.LiveViewTest

  alias Mangalixir.LibraryScan.Scan
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Repo

  setup do
    library_dir =
      System.tmp_dir!()
      |> Path.join("mangalixir-scan-live-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library_dir)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library_dir)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library_dir)
    end)

    %{library: library_dir, admin_conn: log_in_user(build_conn(), admin_user_fixture())}
  end

  test "sends visitors who are not admins away", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/admin/library")

    user_conn = log_in_user(build_conn(), user_fixture())
    assert {:error, {:redirect, %{to: "/"}}} = live(user_conn, ~p"/admin/library")
  end

  test "shows the empty state before the first scan", %{admin_conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/admin/library")

    assert has_element?(view, "#library-scan-empty")
    assert has_element?(view, "#library-scan-start")
    assert has_element?(view, "#library-scan-root")
  end

  test "scans the library and shows what it found", %{admin_conn: conn, library: library} do
    folder = Path.join(library, "[Mina Fox] Neon Tide")
    File.mkdir_p!(folder)
    File.write!(Path.join(folder, "01.png"), "page")

    {:ok, view, _html} = live(conn, ~p"/admin/library")
    view |> element("#library-scan-start") |> render_click()

    assert has_element?(view, "#library-scan-current-status[data-status='completed']")
    assert view |> element("#library-scan-counter-created dd") |> render() =~ "1"
    assert has_element?(view, "#library-scans li")
    assert Repo.get_by(Manga, source_path: "[Mina Fox] Neon Tide")
  end

  test "follows the progress broadcast by the scan", %{admin_conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/admin/library")

    {:ok, scan} =
      %Scan{}
      |> Scan.changeset(%{
        status: "running",
        started_at: DateTime.utc_now(:second),
        found: 4,
        pending: 2,
        created: 2
      })
      |> Repo.insert()

    Phoenix.PubSub.broadcast(Mangalixir.PubSub, "library_scan", {:library_scan, scan})

    assert has_element?(view, "#library-scan-current-status[data-status='running']")
    assert has_element?(view, "#library-scan-progress[aria-valuenow='50']")
    assert has_element?(view, "#library-scan-start[disabled]")
  end

  test "says when a scan is already running", %{admin_conn: conn} do
    {:ok, _scan} =
      %Scan{}
      |> Scan.changeset(%{status: "running", started_at: DateTime.utc_now(:second)})
      |> Repo.insert()

    {:ok, view, _html} = live(conn, ~p"/admin/library")

    assert has_element?(view, "#library-scan-start[disabled]")
    assert render_click(view, "start_scan", %{}) =~ "already running"
  end

  test "lists what has no metadata and looks up what waits", %{admin_conn: conn} do
    {:ok, manga} =
      Mangalixir.Mangas.create_manga(%{title: "Neon Tide"}, %{
        metadata_provider: "folder",
        metadata_status: "pending"
      })

    {:ok, view, _html} = live(conn, ~p"/admin/library")

    assert has_element?(view, "#library-scan-unidentified-empty")
    refute has_element?(view, "#library-scan-unidentified-manga-#{manga.id}")

    # The lookup runs inline in the tests, where every provider is unavailable.
    assert view |> element("#library-scan-fetch-metadata") |> render_click() =~ "1 item"
    assert has_element?(view, "#library-scan-unidentified-manga-#{manga.id}", "Neon Tide")

    assert has_element?(
             view,
             "#library-scan-unidentified-manga-#{manga.id} a[href='/admin/mangas/#{manga.id}/identify']"
           )

    Phoenix.PubSub.broadcast(Mangalixir.PubSub, "metadata", {:metadata_fetched, :manga, manga.id})
    assert has_element?(view, "#library-scan-unidentified-manga-#{manga.id}")
  end
end
