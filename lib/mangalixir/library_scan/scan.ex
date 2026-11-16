defmodule Mangalixir.LibraryScan.Scan do
  @moduledoc """
  One pass of the library scan: what it found and what it did with it.

  `pending` counts the new folders still waiting for their import job. The
  scan is `completed` once it reaches zero. `errors` and `warnings` are lists
  of `%{"path" => ..., "message" => ...}`.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @statuses ~w(running completed aborted failed)
  @counters ~w(found pending created updated moved removed failed)a

  @timestamps_opts [type: :utc_datetime]

  schema "library_scans" do
    field :status, :string, default: "running"
    field :started_at, :utc_datetime
    field :finished_at, :utc_datetime
    field :found, :integer, default: 0
    field :pending, :integer, default: 0
    field :created, :integer, default: 0
    field :updated, :integer, default: 0
    field :moved, :integer, default: 0
    field :removed, :integer, default: 0
    field :failed, :integer, default: 0

    field :errors, {:array, :map}, default: []
    field :warnings, {:array, :map}, default: []

    timestamps()
  end

  @doc """
  The statuses a scan goes through.

  ## Examples

      iex> statuses()
      ["running", "completed", "aborted", "failed"]

  """
  def statuses, do: @statuses

  @doc """
  The fields that count what a scan found and did.

  ## Examples

      iex> counters()
      [:found, :pending, :created, :updated, :moved, :removed, :failed]

  """
  def counters, do: @counters

  @doc """
  The changeset of a scan. Only one scan may be running at a time.

  ## Examples

      iex> changeset(%Scan{}, %{started_at: DateTime.utc_now(:second)}).valid?
      true

      iex> changeset(%Scan{}, %{status: "paused"}).valid?
      false

  """
  def changeset(scan, attrs) do
    scan
    |> cast(attrs, [:status, :started_at, :finished_at, :errors, :warnings | @counters])
    |> validate_required([:status, :started_at])
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint(:status,
      name: :library_scans_one_running_index,
      message: "another scan is running"
    )
  end

  @doc """
  True while the scan runs.

  ## Examples

      iex> running?(%Scan{status: "running"})
      true

      iex> running?(nil)
      false

  """
  def running?(%__MODULE__{status: "running"}), do: true
  def running?(_scan), do: false
end
