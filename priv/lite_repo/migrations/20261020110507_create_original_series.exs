defmodule Mangalixir.LiteRepo.Migrations.CreateOriginalSeries do
  use Ecto.Migration

  alias Mangalixir.Dialect

  def change do
    create table(:original_series) do
      add :name, :string, null: false
      add :display_title, :string
      add :alternative_names, {:array, :string}, null: false, default: []
      add :author, :string
      add :status, :string, null: false, default: "ongoing"
      add :language, :string
      add :description, :text
      add :cover, :text
      add :metadata_provider, :string
      add :metadata_provider_id, :string
      add :metadata_status, :string
      add :metadata_checked_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:original_series, [:name])
    create index(:original_series, [:metadata_status])

    create table(:original_series_keys, primary_key: false) do
      add :original_series_id, references(:original_series, on_delete: :delete_all), null: false
      add :key, :string, null: false
    end

    create index(:original_series_keys, [:key])
    create index(:original_series_keys, [:original_series_id])

    key = Dialect.Lite.match_key_sql("value")

    execute(
      """
      CREATE TRIGGER original_series_keys_insert AFTER INSERT ON original_series BEGIN
        DELETE FROM original_series_keys WHERE original_series_id = new.id;
        INSERT INTO original_series_keys (original_series_id, key)
        SELECT DISTINCT new.id, key FROM (SELECT #{key} AS key FROM (SELECT new.name AS value UNION ALL SELECT value FROM json_each(new.alternative_names))) WHERE key <> '';
      END
      """,
      "DROP TRIGGER original_series_keys_insert"
    )

    execute(
      """
      CREATE TRIGGER original_series_keys_update AFTER UPDATE OF name, alternative_names ON original_series BEGIN
        DELETE FROM original_series_keys WHERE original_series_id = new.id;
        INSERT INTO original_series_keys (original_series_id, key)
        SELECT DISTINCT new.id, key FROM (SELECT #{key} AS key FROM (SELECT new.name AS value UNION ALL SELECT value FROM json_each(new.alternative_names))) WHERE key <> '';
      END
      """,
      "DROP TRIGGER original_series_keys_update"
    )
  end
end
