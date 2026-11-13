defmodule Mangalixir.LibraryScan.Scan do
  @moduledoc """
  One pass of the library scan: what it found and what it did with it.

  `pending` counts the new folders still waiting for their import job. The
  scan is `completed` once it reaches zero.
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
    # Lists of %{"path" => ..., "message" => ...}.
    field :errors, {:array, :map}, default: []
    field :warnings, {:array, :map}, default: []

    timestamps()
  end

  def statuses, do: @statuses
  def counters, do: @counters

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

  def running?(%__MODULE__{status: "running"}), do: true
  def running?(_scan), do: false
end
