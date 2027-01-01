defmodule Mangalixir.LiteRepo.Migrations.CreateAppSettings do
  use Ecto.Migration

  def change do
    create table(:app_settings, primary_key: false) do
      add :id, :integer, primary_key: true
      add :adult_mode, :boolean, null: false
      add :adult_logo, :boolean, null: false
      add :show_adult_alert, :boolean, null: false
      add :adult_alert_fallback_url, :string, null: false
      add :blacklisted_tags, {:array, :string}, null: false
      add :default_language, :string, null: false
      add :default_theme, :string, null: false
      add :public_library, :boolean, null: false
      add :show_continue_reading, :boolean, null: false
      add :show_series, :boolean, null: false
      add :show_parodies, :boolean, null: false
      add :mangas_per_page, :integer, null: false
      add :reader_direction, :string, null: false
      add :reader_page_mode, :string, null: false
      add :upload_path, :string, null: false
      add :pregenerate_thumbnails, :boolean, null: false, default: false
      add :library_scan_enabled, :boolean, null: false, default: true
      add :library_scan_interval_minutes, :integer, null: false, default: 60
      add :metadata_fetch_enabled, :boolean, null: false, default: true

      add :metadata_providers, {:array, :string},
        null: false,
        default: ~w(ehentai nhentai anilist mangadex bangumi)

      timestamps(type: :utc_datetime)
    end

    create constraint(:app_settings, :single_row, check: "id = 1")
  end
end
