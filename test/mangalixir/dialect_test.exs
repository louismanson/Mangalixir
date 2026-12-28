defmodule Mangalixir.DialectTest do
  use Mangalixir.DataCase, async: true

  alias Mangalixir.Dialect
  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries

  defp manga!(attrs) do
    {:ok, manga} = %{title: "Dawn Runner"} |> Map.merge(attrs) |> Mangas.create_manga()
    manga
  end

  defp series!(name, alternative_names \\ []) do
    {:ok, series} =
      Mangas.create_original_series(%{name: name, alternative_names: alternative_names})

    series
  end

  defp titles(filter), do: Manga |> where(^filter) |> Repo.all() |> Enum.map(& &1.title)

  describe "contains_text/2 and any_contains_text/2" do
    test "ignore the case" do
      manga!(%{title: "Neon Tide", artists: ["Ana Ray"]})
      manga!(%{title: "Moon Drift", artists: ["Mina Fox"]})

      assert titles(Dialect.contains_text(:title, "%neon%")) == ["Neon Tide"]
      assert titles(Dialect.any_contains_text(:artists, "%ana%")) == ["Neon Tide"]
    end

    test "take the escaped wildcards as they are" do
      manga!(%{title: "100% Love", tags: ["a_b"]})
      manga!(%{title: "100 Loves", tags: ["axb"]})

      assert titles(Dialect.contains_text(:title, "%100\\%%")) == ["100% Love"]
      assert titles(Dialect.any_contains_text(:tags, "%a\\_b%")) == ["100% Love"]
    end
  end

  test "overlaps/2 needs one value in common" do
    manga!(%{title: "Neon Tide", tags: ["action", "gore"]})
    manga!(%{title: "Moon Drift", tags: ["comedy"]})
    manga!(%{title: "Sea Glass", tags: []})

    assert titles(Dialect.overlaps(:tags, ["gore", "horror"])) == ["Neon Tide"]
    assert titles(Dialect.overlaps(:tags, [])) == []
  end

  test "list_values/2 and sum_lengths/2 read every value of a list" do
    manga!(%{tags: ["action", "gore"]})
    manga!(%{tags: ["action"]})
    manga!(%{tags: []})

    values = Manga |> Dialect.list_values(:tags) |> Repo.all() |> Enum.map(& &1.name)

    assert Enum.sort(values) == ["action", "action", "gore"]
    assert Manga |> Dialect.sum_lengths(:tags) |> Repo.one() == 3
  end

  describe "the names of a series" do
    test "are compared by their match key" do
      names = ["Kanojo, Okarishimasu!", "one-piece (tv)", "ナルト・疾風伝", "Fate/Zero", "it's & \"me\""]
      Enum.each(names, &series!("main #{&1}", [&1]))
      Enum.each(names, &manga!(%{title: &1, series: [&1]}))

      for name <- names, key = MangaField.match_key(name) do
        assert [%OriginalSeries{name: "main" <> _}] = Mangas.list_original_series_by_names([key])
        assert titles(Dialect.parody_of([key])) == [name]
      end
    end

    test "follow the changes of the series and its mangas" do
      series = series!("naruto", ["shippuden"])
      manga = manga!(%{series: ["shippuden"]})
      assert [%{parody_count: 1}] = Mangas.list_original_series_with_counts()

      {:ok, _manga} = Mangas.update_manga(manga, %{series: ["bleach"]})
      assert [%{parody_count: 0}] = Mangas.list_original_series_with_counts()

      {:ok, _series} = Mangas.update_original_series(series, %{alternative_names: ["bleach"]})
      assert [%{parody_count: 1}] = Mangas.list_original_series_with_counts()
      assert [%{name: "bleach", manga_count: 1}] = Mangas.list_series_names_with_counts()
      assert [%{original_series: %{name: "naruto"}}] = Mangas.list_series_names_with_counts()
      assert Mangas.list_original_series_by_names(["shippuden"]) == []
    end

    test "with only punctuation match nothing" do
      series!("***")
      manga!(%{series: ["!!!"]})

      assert [%{parody_count: 0}] = Mangas.list_original_series_with_counts()
      assert [%{original_series: nil}] = Mangas.list_series_names_with_counts()
    end
  end
end
