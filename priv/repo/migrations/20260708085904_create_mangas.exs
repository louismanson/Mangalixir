defmodule Mangalixir.Repo.Migrations.CreateMangas do
  use Ecto.Migration

  def change do
    create table(:series) do
      add :name, :string, null: false
      add :display_title, :string
      add :author, :string
      add :status, :string, default: "ongoing"
      add :description, :text
      add :cover, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:series, [:name])

    create table(:mangas) do
      add :title, :string, null: false
      add :alternative_title, :string
      add :artists, {:array, :string}, null: false, default: []
      add :description, :text
      add :circle, :string
      add :tags, {:array, :string}, null: false, default: []
      add :type, :string
      add :language, :string
      add :files, {:array, :string}, null: false, default: []
      add :parodys, {:array, :string}, null: false, default: []
      add :characters, {:array, :string}, null: false, default: []
      add :finished, :boolean, null: false, default: false
      add :chapter_number, :decimal, precision: 6, scale: 1
      add :series_id, references(:series, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:mangas, [:series_id, :chapter_number])
    create index(:mangas, [:parodys], using: :gin)
  end
end
