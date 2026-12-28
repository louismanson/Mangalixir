defmodule Mangalixir.LiteRepo.Migrations.CreateMangas do
  use Ecto.Migration

  alias Mangalixir.Dialect

  def change do
    create table(:mangas) do
      add :title, :text, null: false
      add :alternative_title, :text
      add :artists, {:array, :string}, null: false, default: []
      add :description, :text
      add :circle, :string
      add :tags, {:array, :string}, null: false, default: []
      add :type, :string
      add :language, :string
      add :files, {:array, :text}, null: false, default: []
      add :format, :string, null: false, default: "images"
      add :cover, :text
      add :series, {:array, :text}, null: false, default: []
      add :characters, {:array, :string}, null: false, default: []
      add :finished, :boolean, null: false, default: false
      add :original_series_id, references(:original_series, on_delete: :restrict)
      add :chapter_number, :decimal
      add :source_path, :text
      add :content_signature, :string
      add :metadata_provider, :string
      add :metadata_provider_id, :string
      add :metadata_status, :string
      add :metadata_checked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:mangas, [:original_series_id, :chapter_number])
    create unique_index(:mangas, [:source_path])
    create index(:mangas, [:content_signature])
    create index(:mangas, [:metadata_status])

    create unique_index(
             :mangas,
             [:original_series_id, :chapter_number, "coalesce(language, '')", :format],
             name: :mangas_original_series_chapter_language_index
           )

    create constraint(:mangas, :chapter_number_requires_original_series,
             check: "chapter_number IS NULL OR original_series_id IS NOT NULL"
           )

    create table(:manga_series_keys, primary_key: false) do
      add :manga_id, references(:mangas, on_delete: :delete_all), null: false
      add :key, :string, null: false
    end

    create index(:manga_series_keys, [:key])
    create index(:manga_series_keys, [:manga_id])

    key = Dialect.Lite.match_key_sql("value")

    execute(
      """
      CREATE TRIGGER manga_series_keys_insert AFTER INSERT ON mangas BEGIN
        DELETE FROM manga_series_keys WHERE manga_id = new.id;
        INSERT INTO manga_series_keys (manga_id, key)
        SELECT DISTINCT new.id, key FROM (SELECT #{key} AS key FROM json_each(new.series)) WHERE key <> '';
      END
      """,
      "DROP TRIGGER manga_series_keys_insert"
    )

    execute(
      """
      CREATE TRIGGER manga_series_keys_update AFTER UPDATE OF series ON mangas BEGIN
        DELETE FROM manga_series_keys WHERE manga_id = new.id;
        INSERT INTO manga_series_keys (manga_id, key)
        SELECT DISTINCT new.id, key FROM (SELECT #{key} AS key FROM json_each(new.series)) WHERE key <> '';
      END
      """,
      "DROP TRIGGER manga_series_keys_update"
    )
  end
end
