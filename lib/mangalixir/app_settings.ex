defmodule Mangalixir.AppSettings do
  @moduledoc """
  The global settings of the app, managed from the admin.
  """

  alias Mangalixir.AppSettings.AppSetting
  alias Mangalixir.Repo

  def languages, do: AppSetting.languages()
  def themes, do: AppSetting.themes()
  def reader_directions, do: AppSetting.reader_directions()
  def reader_page_modes, do: AppSetting.reader_page_modes()

  @doc """
  The saved settings, or the defaults when they were never saved.
  """
  def get_settings do
    Repo.one(AppSetting) || %AppSetting{}
  end

  def update_settings(attrs) do
    get_settings()
    |> AppSetting.changeset(attrs)
    |> Repo.insert_or_update()
  end

  def change_settings(%AppSetting{} = app_setting, attrs \\ %{}) do
    AppSetting.changeset(app_setting, attrs)
  end
end
