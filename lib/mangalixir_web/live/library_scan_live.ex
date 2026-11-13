defmodule MangalixirWeb.LibraryScanLive do
  @moduledoc """
  The admin page of the library scan: starts a scan, follows its progress
  live and lists the recent scans with what they found.
  """
  use MangalixirWeb, :live_view

  alias Mangalixir.AppSettings
  alias Mangalixir.Library
  alias Mangalixir.LibraryScan
  alias Mangalixir.LibraryScan.Scan
  alias Mangalixir.MetadataProviders

  @recent_limit 10
  @unidentified_limit 20

  @impl true
  def mount(_params, _session, socket) do
    socket
    |> connected?()
    |> subscribe()

    settings = AppSettings.get_settings()
    scans = LibraryScan.list_recent_scans(@recent_limit)

    socket
    |> assign(:page_title, gettext("Library scan"))
    |> assign(:library_root, Library.root())
    |> assign(:scan_enabled, settings.library_scan_enabled)
    |> assign(:scan_interval, settings.library_scan_interval_minutes)
    |> assign(:metadata_enabled, settings.metadata_fetch_enabled)
    |> stream_configure(:unidentified, dom_id: &"library-scan-unidentified-#{&1.kind}-#{&1.id}")
    |> load_unidentified()
    |> assign(:current_scan, List.first(scans))
    |> assign(:scans_empty?, scans == [])
    |> stream(:scans, scans)
    |> then(&{:ok, &1})
  end

  defp subscribe(true = _connected?) do
    LibraryScan.subscribe()
    MetadataProviders.subscribe()
  end

  defp subscribe(false = _connected?), do: :ok

  @impl true
  def handle_event("start_scan", _params, socket) do
    LibraryScan.start_scan()
    |> started_scan(socket)
    |> then(&{:noreply, &1})
  end

  def handle_event("fetch_metadata", _params, socket) do
    MetadataProviders.enqueue_pending_fetches()
    |> fetched_metadata(socket)
    |> then(&{:noreply, &1})
  end

  defp fetched_metadata(0, socket),
    do: put_flash(socket, :info, gettext("Nothing is waiting for a metadata lookup."))

  # The list refreshes as each lookup finishes, see `handle_info/2`.
  defp fetched_metadata(count, socket) do
    put_flash(
      socket,
      :info,
      ngettext(
        "Looking up the metadata of 1 item.",
        "Looking up the metadata of %{count} items.",
        count
      )
    )
  end

  defp load_unidentified(socket) do
    unidentified = MetadataProviders.list_unidentified(@unidentified_limit)

    socket
    |> stream(:unidentified, unidentified, reset: true)
  end

  defp started_scan({:ok, scan}, socket) do
    socket
    |> show_scan(scan)
    |> put_flash(:info, gettext("Scanning the library."))
  end

  defp started_scan({:error, :already_running}, socket),
    do: put_flash(socket, :error, gettext("A scan is already running."))

  defp started_scan({:error, {:enqueue_failed, scan}}, socket) do
    socket
    |> show_scan(scan)
    |> put_flash(:error, gettext("The scan could not start. Is Redis running?"))
  end

  @impl true
  def handle_info({:library_scan, %Scan{} = scan}, socket),
    do: {:noreply, show_scan(socket, scan)}

  def handle_info({:metadata_fetched, _kind, _id}, socket),
    do: {:noreply, load_unidentified(socket)}

  defp show_scan(socket, scan) do
    socket
    |> assign(:current_scan, latest_scan(socket.assigns.current_scan, scan))
    |> assign(:scans_empty?, false)
    |> stream_insert(:scans, scan, at: 0)
  end

  defp latest_scan(%Scan{id: current_id} = current, %Scan{id: id}) when current_id > id,
    do: current

  defp latest_scan(_current, scan), do: scan

  ## Template helpers

  def running?(scan), do: Scan.running?(scan)

  @doc """
  The share of the new folders already imported, from 0 to 100.
  """
  def progress(%Scan{created: created, failed: failed, pending: pending}) do
    done = created + failed
    progress_percent(done, done + max(pending, 0))
  end

  defp progress_percent(_done, 0), do: 100
  defp progress_percent(done, total), do: div(done * 100, total)

  def status_label("running"), do: gettext("Running")
  def status_label("completed"), do: gettext("Completed")
  def status_label("aborted"), do: gettext("Aborted")
  def status_label("failed"), do: gettext("Failed")

  def status_icon("running"), do: "hero-arrow-path"
  def status_icon("completed"), do: "hero-check-circle"
  def status_icon("aborted"), do: "hero-exclamation-triangle"
  def status_icon("failed"), do: "hero-x-circle"

  def status_class("running"), do: "bg-accent/12 text-accent"
  def status_class("completed"), do: "bg-success/12 text-success"
  def status_class("aborted"), do: "bg-warning/12 text-warning"
  def status_class("failed"), do: "bg-danger/12 text-danger"

  def counters(%Scan{} = scan) do
    [
      {"found", gettext("Folders"), scan.found, "hero-folder"},
      {"created", gettext("New"), scan.created, "hero-plus-circle"},
      {"updated", gettext("Updated"), scan.updated, "hero-arrow-path-rounded-square"},
      {"moved", gettext("Moved"), scan.moved, "hero-arrows-right-left"},
      {"removed", gettext("Removed"), scan.removed, "hero-trash"},
      {"failed", gettext("Failed"), scan.failed, "hero-exclamation-circle"}
    ]
  end

  def issues(%Scan{errors: errors, warnings: warnings}) do
    Enum.map(errors, &{:error, &1}) ++ Enum.map(warnings, &{:warning, &1})
  end

  def identify_path(%{kind: :manga, id: id}), do: ~p"/admin/mangas/#{id}/identify"
  def identify_path(%{kind: :series, id: id}), do: ~p"/admin/original-series/#{id}/identify"

  def unidentified_status("unavailable"), do: gettext("Site unavailable")
  def unidentified_status(_status), do: gettext("No sure match")

  def issue_path(%{"path" => ""}), do: gettext("Library")
  def issue_path(%{"path" => path}), do: path

  def format_time(%DateTime{} = time), do: Calendar.strftime(time, "%Y-%m-%d %H:%M UTC")

  def duration(%Scan{finished_at: nil}), do: nil

  def duration(%Scan{started_at: started_at, finished_at: finished_at}) do
    finished_at
    |> DateTime.diff(started_at)
    |> duration_text()
  end

  defp duration_text(seconds) when seconds < 60, do: gettext("%{count} s", count: seconds)

  defp duration_text(seconds),
    do:
      gettext("%{minutes} min %{seconds} s", minutes: div(seconds, 60), seconds: rem(seconds, 60))
end
