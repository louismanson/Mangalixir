defmodule Mangalixir.Repo.Migrations.CreateOriginalSeries do
  use Ecto.Migration

  def change do
    create table(:original_series) do
      add :name, :string, null: false
      add :display_title, :string
      add :author, :string
      add :status, :string, null: false, default: "ongoing"
      add :description, :text
      add :cover, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:original_series, [:name])
  end
end
