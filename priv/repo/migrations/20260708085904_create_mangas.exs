defmodule Mangalixir.Repo.Migrations.CreateMangas do
  use Ecto.Migration

  def change do
    create table(:mangas) do
      add :title, :string, null: false
      add :artists, {:array, :string}, null: false, default: []
      add :description, :text
      add :circle, :string
      add :tags, {:array, :string}, null: false, default: []
      add :type, :string
      add :language, :string
      add :files, {:array, :string}, null: false, default: []
      add :parodys, {:array, :string}, null: false, default: []
      add :characters, {:array, :string}, null: false, default: []

      timestamps(type: :utc_datetime)
    end
  end
end
