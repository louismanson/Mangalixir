defmodule Mangalixir.AppSettings do
  @moduledoc """
  The global settings of the app, managed from the admin.
  """

  import Ecto.Changeset, only: [add_error: 3, apply_action: 2]

  alias Mangalixir.AppSettings.AppSetting
  alias Mangalixir.Library
  alias Mangalixir.Repo

  @doc """
  The languages the app can be shown in.

  ## Examples

      iex> languages()
      ["en", "es", "pt_BR", "ko", "ja", "zh"]

  """
  def languages, do: AppSetting.languages()

  @doc """
  The themes a visitor can start with.

  ## Examples

      iex> themes()
      ["system", "light", "dark"]

  """
  def themes, do: AppSetting.themes()

  @doc """
  The directions the reader can turn pages in.

  ## Examples

      iex> reader_directions()
      ["rtl", "ltr"]

  """
  def reader_directions, do: AppSetting.reader_directions()

  @doc """
  How many pages the reader shows at once.

  ## Examples

      iex> reader_page_modes()
      ["single", "double"]

  """
  def reader_page_modes, do: AppSetting.reader_page_modes()

  @doc """
  The saved settings, or the defaults when they were never saved.

  ## Examples

      iex> get_settings()
      %AppSetting{}

  """
  def get_settings do
    Repo.one(AppSetting) || %AppSetting{upload_path: Library.default_root()}
  end

  @doc """
  Saves the settings. A new upload path takes the library with it, unless
  `LIBRARY_PATH` fixes the folder, which ignores the posted one.

  ## Examples

      iex> update_settings(%{"mangas_per_page" => 24})
      {:ok, %AppSetting{}}

      iex> update_settings(%{"mangas_per_page" => 0})
      {:error, %Ecto.Changeset{}}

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

  @doc """
  Returns an `%Ecto.Changeset{}` for the settings form.

  ## Examples

      iex> change_settings(app_setting)
      %Ecto.Changeset{data: %AppSetting{}}

  """
  def change_settings(%AppSetting{} = app_setting, attrs \\ %{}) do
    AppSetting.changeset(app_setting, attrs)
  end
end
