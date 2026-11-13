defmodule Mangalixir.Repo.Migrations.CreateLibraryScans do
  use Ecto.Migration

  def change do
    create table(:library_scans) do
      add :status, :string, null: false
      add :started_at, :utc_datetime, null: false
      add :finished_at, :utc_datetime
      add :found, :integer, null: false, default: 0
      add :pending, :integer, null: false, default: 0
      add :created, :integer, null: false, default: 0
      add :updated, :integer, null: false, default: 0
      add :moved, :integer, null: false, default: 0
      add :removed, :integer, null: false, default: 0
      add :failed, :integer, null: false, default: 0
      add :errors, {:array, :map}, null: false, default: []
      add :warnings, {:array, :map}, null: false, default: []

      timestamps(type: :utc_datetime)
    end

    create index(:library_scans, [:started_at])

    # Only one scan runs at a time.
    create unique_index(:library_scans, [:status],
             where: "status = 'running'",
             name: :library_scans_one_running_index
           )
  end
end
