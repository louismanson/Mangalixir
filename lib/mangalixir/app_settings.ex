defmodule Mangalixir.AppSettings do
  @moduledoc """
  The global settings of the app, managed from the admin.
  """

  import Ecto.Changeset, only: [add_error: 3, apply_action: 2]

  alias Mangalixir.AppSettings.AppSetting
  alias Mangalixir.Library
  alias Mangalixir.Repo

  def languages, do: AppSetting.languages()
  def themes, do: AppSetting.themes()
  def reader_directions, do: AppSetting.reader_directions()
  def reader_page_modes, do: AppSetting.reader_page_modes()

  @doc """
  The saved settings, or the defaults when they were never saved.
  """
  def get_settings do
    Repo.one(AppSetting) || %AppSetting{upload_path: Library.default_root()}
  end

  @doc """
  Saves the settings. A new upload path takes the library with it, unless
  `LIBRARY_PATH` fixes the folder, which ignores the posted one.
  """
  def update_settings(attrs) do
    get_settings()
    |> AppSetting.changeset(drop_locked_upload_path(attrs, Library.locked?()))
    |> save_settings()
  end

  defp drop_locked_upload_path(attrs, true = _locked?),
    do: Map.drop(attrs, [:upload_path, "upload_path"])

  defp drop_locked_upload_path(attrs, false = _locked?), do: attrs

  defp save_settings(%Ecto.Changeset{valid?: true, changes: %{upload_path: to}} = changeset) do
    case Library.move(Library.root(), to) do
      :ok ->
        Repo.insert_or_update(changeset)

      {:error, message} ->
        changeset
        |> add_error(:upload_path, message)
        |> apply_action(:update)
    end
  end

  defp save_settings(changeset), do: Repo.insert_or_update(changeset)

  def change_settings(%AppSetting{} = app_setting, attrs \\ %{}) do
    AppSetting.changeset(app_setting, attrs)
  end
end
