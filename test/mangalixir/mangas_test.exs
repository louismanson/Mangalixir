defmodule Mangalixir.MangasTest do
  use Mangalixir.DataCase

  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.Series

  describe "mangas" do
    @valid_attrs %{
      title: "Dawn Runner",
      alternative_title: "Morning Runner",
      artists: ["Akira Lane"],
      description: "A short manga.",
      circle: "Moon Press",
      tags: ["action", "sci-fi"],
      type: "manga",
      language: "english",
      files: ["/uploads/page-1.jpg", "/uploads/page-2.jpg"],
      parodys: ["Original"],
      characters: ["Mika"],
      finished: true
    }

    @update_attrs %{
      title: "Night Runner",
      alternative_title: "Evening Runner",
      artists: ["Nora Ink"],
      description: "Updated.",
      circle: "Sun Press",
      tags: ["drama"],
      type: "doujinshi",
      language: "spanish",
      files: ["/uploads/updated-page-1.jpg"],
      parodys: ["Another Story"],
      characters: ["Ren"],
      finished: false
    }

    @invalid_attrs %{title: nil}

    test "list_mangas/0 returns all mangas" do
      manga = manga_fixture()

      assert Mangas.list_mangas() == [manga]
    end

    test "search_mangas/1 returns mangas matching searchable metadata" do
      matching_manga =
        manga_fixture(%{
          title: "Silent Harbor",
          artists: ["Mina Ink"],
          circle: "Blue Studio",
          tags: ["ocean"],
          parodys: ["Original"],
          characters: ["Lia"]
        })

      other_manga =
        manga_fixture(%{
          title: "Desert Lights",
          artists: ["Nora Lane"],
          circle: "Sun Press",
          tags: ["drama"]
        })

      assert Mangas.search_mangas("blue studio") == [matching_manga]
      assert Mangas.search_mangas("ocean") == [matching_manga]
      refute other_manga in Mangas.search_mangas("mina")
    end

    test "search_mangas/1 combines multiple manga field terms" do
      matching_manga =
        manga_fixture(%{
          title: "Shared Glasses",
          tags: ["female:glasses", "male:glasses"]
        })

      manga_fixture(%{
        title: "Single Glasses",
        tags: ["female:glasses"]
      })

      manga_fixture(%{
        title: "Other Field",
        tags: ["male:glasses"]
      })

      assert Mangas.search_mangas("female:glasses male:glasses") == [matching_manga]
    end

    test "search_mangas/1 returns all mangas for a blank query" do
      manga = manga_fixture()

      assert Mangas.search_mangas("   ") == [manga]
    end

    test "get_manga!/1 returns the manga with ordered files" do
      manga = manga_fixture(%{files: ["/images/1.jpg", "/images/2.jpg"]})

      found_manga = Mangas.get_manga!(manga.id)

      assert found_manga.id == manga.id
      assert found_manga.files == ["/images/1.jpg", "/images/2.jpg"]
    end

    test "create_manga/1 with valid data creates a manga" do
      {:ok, series} = Mangas.get_or_create_series("Original")

      assert {:ok, %Manga{} = manga} = Mangas.create_manga(@valid_attrs)
      assert manga.title == "Dawn Runner"
      assert manga.alternative_title == "Morning Runner"
      assert manga.artists == ["Akira Lane"]
      assert manga.description == "A short manga."
      assert manga.circle == "Moon Press"
      assert manga.tags == ["action", "sci-fi"]
      assert manga.type == "manga"
      assert manga.language == "english"
      assert manga.files == ["/uploads/page-1.jpg", "/uploads/page-2.jpg"]
      assert manga.parodys == ["Original"]
      assert manga.characters == ["Mika"]
      assert manga.finished == true

      assert {:ok, %Manga{} = manga} =
               @valid_attrs
               |> Map.put(:title, "Series Story")
               |> Map.put(:series_id, series.id)
               |> Mangas.create_manga()

      assert manga.series_id == series.id
    end

    test "list_series/0 returns series ordered by name" do
      {:ok, later_series} = Mangas.get_or_create_series("zeta_story")
      {:ok, first_series} = Mangas.get_or_create_series("alpha_story")

      assert Mangas.list_series() == [first_series, later_series]
    end

    test "list_mangas_by_field/2 returns mangas that belong to a series" do
      {:ok, series} = Mangas.get_or_create_series("Original")
      series_manga = manga_fixture(%{title: "Series Chapter", series_id: series.id})
      other_manga = manga_fixture(%{title: "Loose Chapter"})

      assert Mangas.list_mangas_by_field("series", "original") == [series_manga]
      refute other_manga in Mangas.list_mangas_by_field("series", "original")
    end

    test "get_or_create_series/1 normalizes and reuses names" do
      assert {:ok, %Series{} = series} = Mangas.get_or_create_series("Original Story")
      assert {:ok, %Series{} = same_series} = Mangas.get_or_create_series("original_story")

      assert series.id == same_series.id
      assert series.name == "original_story"
    end

    test "get_or_create_series/2 stores a series cover" do
      assert {:ok, %Series{} = series} =
               Mangas.get_or_create_series("Original Story", %{cover: "/uploads/series/cover.jpg"})

      assert series.cover == "/uploads/series/cover.jpg"
    end

    test "create_manga/1 uses a positive imported id when available" do
      assert {:ok, %Manga{} = manga} = Mangas.create_manga(Map.put(@valid_attrs, :id, 777))

      assert manga.id == 777
    end

    test "create_manga/1 autogenerates id when imported id already exists" do
      assert {:ok, %Manga{} = existing_manga} =
               Mangas.create_manga(Map.put(@valid_attrs, :id, 778))

      assert {:ok, %Manga{} = manga} =
               @valid_attrs
               |> Map.put(:id, existing_manga.id)
               |> Map.put(:title, "Duplicate Gallery")
               |> Mangas.create_manga()

      assert manga.id != existing_manga.id
      assert manga.title == "Duplicate Gallery"
    end

    test "create_manga/1 keeps autogenerated ids ahead of explicit imported ids" do
      assert {:ok, %Manga{} = imported_manga} =
               @valid_attrs
               |> Map.put(:id, 779)
               |> Map.put(:title, "Imported Gallery")
               |> Mangas.create_manga()

      assert {:ok, %Manga{} = manga} =
               @valid_attrs
               |> Map.put(:title, "Autogenerated Gallery")
               |> Mangas.create_manga()

      assert manga.id > imported_manga.id
    end

    test "create_manga/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Mangas.create_manga(@invalid_attrs)
    end

    test "update_manga/2 with valid data updates the manga" do
      manga = manga_fixture()

      assert {:ok, %Manga{} = manga} = Mangas.update_manga(manga, @update_attrs)
      assert manga.title == "Night Runner"
      assert manga.alternative_title == "Evening Runner"
      assert manga.artists == ["Nora Ink"]
      assert manga.description == "Updated."
      assert manga.circle == "Sun Press"
      assert manga.tags == ["drama"]
      assert manga.type == "doujinshi"
      assert manga.language == "spanish"
      assert manga.files == ["/uploads/updated-page-1.jpg"]
      assert manga.parodys == ["Another Story"]
      assert manga.characters == ["Ren"]
      assert manga.finished == false
    end

    test "delete_manga/1 deletes the manga" do
      manga = manga_fixture()

      assert {:ok, %Manga{}} = Mangas.delete_manga(manga)
      assert_raise Ecto.NoResultsError, fn -> Mangas.get_manga!(manga.id) end
    end

    test "change_manga/1 returns a manga changeset" do
      manga = manga_fixture()

      assert %Ecto.Changeset{} = Mangas.change_manga(manga)
    end

    test "create_manga/1 with chapter_number persists numeric chapter" do
      {:ok, series} = Mangas.get_or_create_series("Bocchi the Rock")

      manga =
        manga_fixture(%{
          title: "Chapter 1",
          series_id: series.id,
          chapter_number: Decimal.new("1.0")
        })

      assert manga.chapter_number == Decimal.new("1.0")
      assert manga.series_id == series.id
    end

    test "list_chapters_for_series/1 returns chapters ordered numerically" do
      {:ok, series} = Mangas.get_or_create_series("One Piece")

      ch10 =
        manga_fixture(%{
          title: "Chapter 10",
          series_id: series.id,
          chapter_number: Decimal.new("10.0")
        })

      ch1 =
        manga_fixture(%{
          title: "Chapter 1",
          series_id: series.id,
          chapter_number: Decimal.new("1.0")
        })

      ch2 =
        manga_fixture(%{
          title: "Chapter 2",
          series_id: series.id,
          chapter_number: Decimal.new("2.0")
        })

      ch10_5 =
        manga_fixture(%{
          title: "Chapter 10.5",
          series_id: series.id,
          chapter_number: Decimal.new("10.5")
        })

      chapters = Mangas.list_chapters_for_series(series.id)
      assert Enum.map(chapters, & &1.id) == [ch1.id, ch2.id, ch10.id, ch10_5.id]
    end

    test "get_adjacent_chapters/1 returns previous and next chapter in series" do
      {:ok, series} = Mangas.get_or_create_series("Chainsaw Man")

      ch1 =
        manga_fixture(%{
          title: "Chapter 1",
          series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      ch2 =
        manga_fixture(%{
          title: "Chapter 2",
          series_id: series.id,
          chapter_number: Decimal.new("2")
        })

      ch3 =
        manga_fixture(%{
          title: "Chapter 3",
          series_id: series.id,
          chapter_number: Decimal.new("3")
        })

      assert Mangas.get_adjacent_chapters(ch1) == {nil, ch2}
      assert Mangas.get_adjacent_chapters(ch2) == {ch1, ch3}
      assert Mangas.get_adjacent_chapters(ch3) == {ch2, nil}

      standalone = manga_fixture(%{title: "Standalone"})
      assert Mangas.get_adjacent_chapters(standalone) == {nil, nil}
    end

    test "list_parodies_for_series/1 finds standalone mangas parodying the series" do
      {:ok, series} = Mangas.get_or_create_series("Frieren")

      parody1 =
        manga_fixture(%{
          title: "Frieren Doujin 1",
          parodys: ["frieren"],
          series_id: nil
        })

      parody2 =
        manga_fixture(%{
          title: "Frieren Doujin 2",
          parodys: ["Frieren"],
          series_id: nil
        })

      other =
        manga_fixture(%{
          title: "Naruto Doujin",
          parodys: ["naruto"],
          series_id: nil
        })

      # Official chapter of the series should NOT be returned as a parody
      _chapter =
        manga_fixture(%{
          title: "Frieren Official Ch 1",
          series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      parodies = Mangas.list_parodies_for_series(series)
      parody_ids = Enum.map(parodies, & &1.id)

      assert parody1.id in parody_ids
      assert parody2.id in parody_ids
      refute other.id in parody_ids
    end

    test "get_original_series_for_manga/1 returns matching series in database" do
      {:ok, series} = Mangas.get_or_create_series("Evangelion")

      parody =
        manga_fixture(%{
          title: "Eva Fan Comic",
          parodys: ["evangelion", "other_unhosted_series"]
        })

      assert [matched_series] = Mangas.get_original_series_for_manga(parody)
      assert matched_series.id == series.id
    end

    test "search_mangas with standalone_only: true excludes series chapters" do
      {:ok, series} = Mangas.get_or_create_series("Bleach")

      standalone = manga_fixture(%{title: "Bleach Doujin", series_id: nil})

      _chapter =
        manga_fixture(%{
          title: "Bleach Chapter 1",
          series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      results = Mangas.search_mangas("bleach", standalone_only: true)
      assert results == [standalone]
    end

    test "series schema stores display_title, author, and status" do
      {:ok, series} =
        Mangas.get_or_create_series("Spy Family", %{
          display_title: "Spy x Family",
          author: "Tatsuya Endo",
          status: "ongoing"
        })

      assert series.name == "spy_family"
      assert series.display_title == "Spy x Family"
      assert series.author == "Tatsuya Endo"
      assert series.status == "ongoing"
    end
  end

  defp manga_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        title: "Dawn Runner",
        alternative_title: "Morning Runner",
        artists: ["Akira Lane"],
        description: "A short manga.",
        circle: "Moon Press",
        tags: ["action"],
        type: "manga",
        language: "english",
        files: ["/uploads/page-1.jpg"],
        parodys: ["Original"],
        characters: ["Mika"],
        finished: true
      })

    {:ok, manga} = Mangas.create_manga(attrs)

    Mangas.get_manga!(manga.id)
  end
end
