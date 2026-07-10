defmodule HitoFak.Seeds do
  @moduledoc """
  Declarative seed data for the application.

  Add or remove values from the lists below, then run:

      mix run priv/repo/seeds.exs

  Seeds are idempotent, so running them multiple times will not duplicate rows.
  """

  alias HitoFak.MangaFields.MangaField
  alias HitoFak.Repo

  @artists []

  @tags %{
    general: [
      "action",
      "adventure",
      "comedy",
      "drama",
      "fantasy",
      "romance",
      "sci-fi",
      "slice of life"
    ],
    female: [
      "glasses"
    ],
    male: [
      "glasses"
    ]
  }

  @circles []

  @types [
    "manga",
    "artist cg",
    "game cg",
    "western"
  ]

  @languages [
    "english",
    "Español"
  ]

  @characters []

  @series [
    "Original"
  ]

  @manga_fields %{
    "artist" => @artists,
    "tag" => @tags,
    "circle" => @circles,
    "type" => @types,
    "language" => @languages,
    "character" => @characters,
    "series" => @series
  }

  def seed! do
    %{manga_fields: seed_manga_fields!()}
  end

  def seed_manga_fields! do
    rows = manga_field_rows()

    {inserted_count, _rows} =
      Repo.insert_all(MangaField, rows,
        on_conflict: :nothing,
        conflict_target: [:kind, :name]
      )

    %{requested: length(rows), inserted: inserted_count}
  end

  def manga_field_values, do: @manga_fields

  defp manga_field_rows do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    valid_kinds = MangaField.kinds()

    @manga_fields
    |> Enum.flat_map(fn {kind, names} ->
      if kind not in valid_kinds do
        raise ArgumentError, "unknown manga field kind #{inspect(kind)}"
      end

      kind
      |> manga_field_names(names)
      |> normalize_names()
      |> Enum.map(fn name ->
        %{
          kind: kind,
          name: name,
          inserted_at: now,
          updated_at: now
        }
      end)
    end)
  end

  defp normalize_names(names) do
    names
    |> Enum.map(&MangaField.normalize_name/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq_by(&String.downcase/1)
  end

  defp manga_field_names("tag", tags) when is_map(tags) do
    tags
    |> Enum.flat_map(fn
      {:general, names} ->
        names

      {group, names} ->
        Enum.map(names, &"#{group}:#{&1}")
    end)
  end

  defp manga_field_names(_kind, names), do: names
end
