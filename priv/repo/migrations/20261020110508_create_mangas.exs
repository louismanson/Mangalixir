defmodule Mangalixir.Repo.Migrations.CreateMangas do
  use Ecto.Migration

  def change do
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
      add :series, {:array, :string}, null: false, default: []
      add :characters, {:array, :string}, null: false, default: []
      add :finished, :boolean, null: false, default: false
      add :original_series_id, references(:original_series, on_delete: :restrict)
      add :chapter_number, :decimal, precision: 6, scale: 1
      # Folder of the pages, relative to the library root.
      add :source_path, :text
      # Fingerprint of the page files, used to follow a folder that was moved.
      add :content_signature, :string
      # Where the metadata came from: upload, info_txt, folder, or a provider.
      add :metadata_provider, :string
      add :metadata_provider_id, :string

      timestamps(type: :utc_datetime)
    end

    create index(:mangas, [:original_series_id, :chapter_number])
    create index(:mangas, [:series], using: :gin)
    create unique_index(:mangas, [:source_path])
    create index(:mangas, [:content_signature])

    create unique_index(
             :mangas,
             [:original_series_id, :chapter_number, "coalesce(language, '')"],
             name: :mangas_original_series_chapter_language_index
           )

    create constraint(:mangas, :chapter_number_requires_original_series,
             check: "chapter_number IS NULL OR original_series_id IS NOT NULL"
           )
  end
end
