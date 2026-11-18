defmodule Mangalixir.LibraryScan.Scheduler do
  @moduledoc """
  Starts the periodic library scan. Every minute it gives up the scans that
  stopped making progress, then checks the settings and starts a scan when
  the last one is older than the interval the admin set.
  Since the last scan lives in the database, a restart doesn't reset the
  interval.
  """
  use GenServer

  alias Mangalixir.AppSettings
  alias Mangalixir.AppSettings.AppSetting
  alias Mangalixir.LibraryScan

  @tick_ms :timer.minutes(1)

  @doc """
  Starts the scheduler under its own name.

  ## Examples

      iex> start_link()
      {:ok, #PID<0.321.0>}

  """
  def start_link(opts \\ []), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @impl true
  def init(_opts) do
    schedule_tick()
    {:ok, %{}}
  end

  @impl true
  def handle_info(:tick, state) do
    LibraryScan.expire_stale_scans()

    AppSettings.get_settings()
    |> maybe_start_scan()

    schedule_tick()
    {:noreply, state}
  end

  defp maybe_start_scan(%AppSetting{library_scan_enabled: true} = settings) do
    settings.library_scan_interval_minutes
    |> LibraryScan.due?()
    |> start_due_scan()
  end

  defp maybe_start_scan(_settings), do: :ok

  defp start_due_scan(true = _due?), do: LibraryScan.start_scan()
  defp start_due_scan(false = _due?), do: :ok

  defp schedule_tick, do: Process.send_after(self(), :tick, @tick_ms)
end
