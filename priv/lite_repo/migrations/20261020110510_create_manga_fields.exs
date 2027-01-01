defmodule Mangalixir.LiteRepo.Migrations.CreateMangaFields do
  use Ecto.Migration

  def change do
    create table(:manga_fields) do
      add :kind, :string, null: false
      add :name, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:manga_fields, [:kind, :name])
    create index(:manga_fields, [:kind])
  end
end
