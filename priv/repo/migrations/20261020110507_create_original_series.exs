defmodule Mangalixir.Repo.Migrations.CreateOriginalSeries do
  use Ecto.Migration

  def change do
    create table(:original_series) do
      add :name, :string, null: false
      add :display_title, :string
      add :alternative_names, {:array, :string}, null: false, default: []
      add :author, :string
      add :status, :string, null: false, default: "ongoing"
      add :language, :string
      add :description, :text
      add :cover, :string
      add :metadata_provider, :string
      add :metadata_provider_id, :string
      add :metadata_status, :string
      add :metadata_checked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:original_series, [:name])
    create index(:original_series, [:metadata_status])
  end
end
