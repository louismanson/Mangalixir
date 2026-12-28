defmodule Mangalixir.MangasTest do
  use Mangalixir.DataCase

  alias Mangalixir.MangaFields.MangaField
  alias Mangalixir.Mangas
  alias Mangalixir.Mangas.Manga
  alias Mangalixir.Mangas.OriginalSeries

  describe "delete_original_series/1" do
    test "deletes the series and keeps its chapters as standalone mangas" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto"})
      {:ok, other} = Mangas.create_original_series(%{name: "Bleach"})

      {:ok, chapter} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1
        })

      {:ok, other_chapter} =
        Mangas.create_manga(%{title: "Bleach 1", original_series_id: other.id, chapter_number: 1})

      assert {:ok, %OriginalSeries{}} = Mangas.delete_original_series(series)

      assert Mangas.get_original_series(series.id) == nil

      assert %Manga{title: "Naruto 1", original_series_id: nil, chapter_number: nil} =
               Repo.get!(Manga, chapter.id)

      assert %Manga{original_series_id: other_id} = Repo.get!(Manga, other_chapter.id)
      assert other_id == other.id
    end
  end

  describe "update_original_series/2" do
    test "credits the chapters to the new author and renames the default titles" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto", author: "Someone"})
      {:ok, other} = Mangas.create_original_series(%{name: "Bleach", author: "Tite Kubo"})

      {:ok, default_title} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1
        })

      {:ok, typed_title} =
        Mangas.create_manga(%{
          title: "The Test",
          original_series_id: series.id,
          chapter_number: 2
        })

      {:ok, other_chapter} =
        Mangas.create_manga(%{title: "Bleach 1", original_series_id: other.id, chapter_number: 1})

      assert {:ok, %OriginalSeries{}} =
               Mangas.update_original_series(series, %{
                 display_title: "NARUTO",
                 author: "Masashi Kishimoto"
               })

      assert %Manga{title: "NARUTO 1", artists: ["masashi_kishimoto"]} =
               Repo.get!(Manga, default_title.id)

      assert %Manga{title: "The Test", artists: ["masashi_kishimoto"]} =
               Repo.get!(Manga, typed_title.id)

      assert %Manga{title: "Bleach 1", artists: ["tite_kubo"]} =
               Repo.get!(Manga, other_chapter.id)
    end

    test "leaves the chapters alone when the series doesn't save" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto", author: "Someone"})

      {:ok, chapter} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1
        })

      assert {:error, %Ecto.Changeset{}} =
               Mangas.update_original_series(series, %{
                 author: "Masashi Kishimoto",
                 status: "lost"
               })

      assert %Manga{title: "Naruto 1", artists: ["someone"]} = Repo.get!(Manga, chapter.id)
    end

    test "gives every chapter of the series the new language" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto"})
      {:ok, other} = Mangas.create_original_series(%{name: "Bleach"})

      {:ok, blank} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1
        })

      {:ok, english} =
        Mangas.create_manga(%{
          title: "Naruto 2",
          original_series_id: series.id,
          chapter_number: 2,
          language: "english"
        })

      {:ok, unnumbered} =
        Mangas.create_manga(%{title: "Naruto Extra", original_series_id: series.id})

      {:ok, other_chapter} =
        Mangas.create_manga(%{
          title: "Bleach 1",
          original_series_id: other.id,
          chapter_number: 1,
          language: "english"
        })

      assert {:ok, %OriginalSeries{language: "español"}} =
               Mangas.update_original_series(series, %{language: "español"})

      assert %Manga{language: "español"} = Repo.get!(Manga, blank.id)
      assert %Manga{language: "español"} = Repo.get!(Manga, english.id)
      assert %Manga{language: "español"} = Repo.get!(Manga, unnumbered.id)
      assert %Manga{language: "english"} = Repo.get!(Manga, other_chapter.id)
    end

    test "keeps the chapter languages when the series language is cleared" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto", language: "english"})

      {:ok, chapter} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1,
          language: "english"
        })

      assert {:ok, %OriginalSeries{language: nil}} =
               Mangas.update_original_series(series, %{language: ""})

      assert %Manga{language: "english"} = Repo.get!(Manga, chapter.id)
    end

    test "keeps the translations of a chapter number apart" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto", language: "english"})

      {:ok, english} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1,
          language: "english"
        })

      {:ok, japanese} =
        Mangas.create_manga(%{
          title: "Naruto 1",
          original_series_id: series.id,
          chapter_number: 1,
          language: "japanese"
        })

      {:ok, spanish} =
        Mangas.create_manga(%{
          title: "Naruto 2",
          original_series_id: series.id,
          chapter_number: 2,
          language: "español"
        })

      {:ok, english_2} =
        Mangas.create_manga(%{
          title: "Naruto 2",
          original_series_id: series.id,
          chapter_number: 2,
          language: "english"
        })

      assert {:ok, %OriginalSeries{}} =
               Mangas.update_original_series(series, %{language: "español"})

      assert %Manga{language: "español"} = Repo.get!(Manga, english.id)
      assert %Manga{language: "japanese"} = Repo.get!(Manga, japanese.id)
      assert %Manga{language: "español"} = Repo.get!(Manga, spanish.id)
      assert %Manga{language: "english"} = Repo.get!(Manga, english_2.id)
    end
  end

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
      series: ["Kanojo Okarishimasu"],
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
      series: ["Another Story"],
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
          series: ["Original"],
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
      {:ok, series} = Mangas.create_original_series(%{name: "Original"})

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
      assert manga.series == ["kanojo_okarishimasu"]
      assert manga.characters == ["Mika"]
      assert manga.finished == true

      assert {:ok, %Manga{} = manga} =
               @valid_attrs
               |> Map.put(:title, "Series Story")
               |> Map.put(:original_series_id, series.id)
               |> Mangas.create_manga()

      assert manga.original_series_id == series.id
    end

    test "list_series/0 returns series ordered by name" do
      {:ok, later_series} = Mangas.create_original_series(%{name: "zeta_story"})
      {:ok, first_series} = Mangas.create_original_series(%{name: "alpha_story"})

      assert Mangas.list_original_series() == [first_series, later_series]
    end

    test "list_mangas_by_field/2 returns mangas that belong to a series" do
      {:ok, series} = Mangas.create_original_series(%{name: "Original"})
      series_manga = manga_fixture(%{title: "Series Chapter", original_series_id: series.id})
      other_manga = manga_fixture(%{title: "Loose Chapter"})

      assert Mangas.list_mangas_by_field("original_series", "original") == [series_manga]
      refute other_manga in Mangas.list_mangas_by_field("original_series", "original")
    end

    test "create_series/1 normalizes names and rejects duplicates" do
      assert {:ok, %OriginalSeries{} = series} =
               Mangas.create_original_series(%{name: "Original Story"})

      assert series.name == "original_story"
      assert series.display_title == "Original Story"

      assert {:error, changeset} = Mangas.create_original_series(%{name: "original_story"})
      assert "has already been taken" in errors_on(changeset).name
    end

    test "create_series/1 stores a series cover" do
      assert {:ok, %OriginalSeries{} = series} =
               Mangas.create_original_series(%{
                 name: "Original Story",
                 cover: "/uploads/series/cover.jpg"
               })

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
      assert manga.series == ["another_story"]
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

    test "a manga can't take a series that is gone" do
      manga = manga_fixture()

      assert {:error, changeset} = Mangas.update_manga(manga, %{original_series_id: 999_999})
      assert %{original_series_id: ["does not exist"]} = errors_on(changeset)
    end

    test "create_manga/1 with chapter_number persists numeric chapter" do
      {:ok, series} = Mangas.create_original_series(%{name: "Bocchi the Rock"})

      manga =
        manga_fixture(%{
          title: "Chapter 1",
          original_series_id: series.id,
          chapter_number: Decimal.new("1.0")
        })

      assert Decimal.equal?(manga.chapter_number, "1.0")
      assert manga.original_series_id == series.id
    end

    test "create_manga/1 takes the artists from the original series author" do
      {:ok, series} =
        Mangas.create_original_series(%{name: "Sono Bisque Doll", author: "Shinichi Fukuda"})

      manga =
        manga_fixture(%{
          title: "Chapter 1",
          artists: ["scan_group"],
          original_series_id: series.id
        })

      assert manga.artists == ["shinichi_fukuda"]
      assert Mangalixir.Repo.get_by(MangaField, kind: "artist", name: "shinichi_fukuda")
    end

    test "create_manga/1 splits an original series author list into artists" do
      {:ok, series} =
        Mangas.create_original_series(%{
          name: "Death Note",
          author: "Tsugumi Ohba, Takeshi Obata"
        })

      manga = manga_fixture(%{title: "Chapter 1", original_series_id: series.id})

      assert manga.artists == ["tsugumi_ohba", "takeshi_obata"]
    end

    test "OriginalSeries.artist_names/1 normalizes a comma separated author" do
      assert OriginalSeries.artist_names(%OriginalSeries{
               author: " Tsugumi Ohba , ,Takeshi Obata"
             }) ==
               ["tsugumi_ohba", "takeshi_obata"]

      assert OriginalSeries.artist_names(%OriginalSeries{author: nil}) == []
    end

    test "create_manga/1 keeps the given artists when the original series has no author" do
      {:ok, series} = Mangas.create_original_series(%{name: "Authorless"})

      manga =
        manga_fixture(%{title: "Chapter 1", artists: ["mina_ink"], original_series_id: series.id})

      assert manga.artists == ["mina_ink"]
    end

    test "update_manga/2 takes the artists from a newly selected original series" do
      {:ok, series} =
        Mangas.create_original_series(%{name: "Chainsaw Man", author: "Tatsuki Fujimoto"})

      manga = manga_fixture(%{title: "Chapter 1", artists: ["mina_ink"]})

      assert {:ok, manga} = Mangas.update_manga(manga, %{original_series_id: series.id})
      assert manga.artists == ["tatsuki_fujimoto"]
    end

    test "list_chapters_for_series/1 returns chapters ordered numerically" do
      {:ok, series} = Mangas.create_original_series(%{name: "One Piece"})

      ch10 =
        manga_fixture(%{
          title: "Chapter 10",
          original_series_id: series.id,
          chapter_number: Decimal.new("10.0")
        })

      ch1 =
        manga_fixture(%{
          title: "Chapter 1",
          original_series_id: series.id,
          chapter_number: Decimal.new("1.0")
        })

      ch2 =
        manga_fixture(%{
          title: "Chapter 2",
          original_series_id: series.id,
          chapter_number: Decimal.new("2.0")
        })

      ch10_5 =
        manga_fixture(%{
          title: "Chapter 10.5",
          original_series_id: series.id,
          chapter_number: Decimal.new("10.5")
        })

      chapters = Mangas.list_chapters_for_original_series(series.id)
      assert Enum.map(chapters, & &1.id) == [ch1.id, ch2.id, ch10.id, ch10_5.id]
    end

    test "chapter numbers keep every decimal place" do
      {:ok, series} = Mangas.create_original_series(%{name: "Berserk"})

      chapters =
        ["1", "0.12", "0.03", "0.1"]
        |> Enum.map(
          &manga_fixture(%{
            title: "Prologue #{&1}",
            original_series_id: series.id,
            chapter_number: Decimal.new(&1)
          })
        )

      [ch1, ch0_12, ch0_03, ch0_1] = chapters

      listed = Mangas.list_chapters_for_original_series(series.id)

      assert Enum.map(listed, & &1.id) == [ch0_03.id, ch0_1.id, ch0_12.id, ch1.id]

      assert Enum.map(listed, &Decimal.to_string(Decimal.normalize(&1.chapter_number))) ==
               ["0.03", "0.1", "0.12", "1"]
    end

    test "get_adjacent_chapters/1 returns previous and next chapter in series" do
      {:ok, series} = Mangas.create_original_series(%{name: "Chainsaw Man"})

      ch1 =
        manga_fixture(%{
          title: "Chapter 1",
          original_series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      ch2 =
        manga_fixture(%{
          title: "Chapter 2",
          original_series_id: series.id,
          chapter_number: Decimal.new("2")
        })

      ch3 =
        manga_fixture(%{
          title: "Chapter 3",
          original_series_id: series.id,
          chapter_number: Decimal.new("3")
        })

      assert Mangas.get_adjacent_chapters(ch1) == {nil, ch2}
      assert Mangas.get_adjacent_chapters(ch2) == {ch1, ch3}
      assert Mangas.get_adjacent_chapters(ch3) == {ch2, nil}

      standalone = manga_fixture(%{title: "Standalone"})
      assert Mangas.get_adjacent_chapters(standalone) == {nil, nil}
    end

    test "list_parodies_for_series/1 finds standalone mangas parodying the series" do
      {:ok, series} = Mangas.create_original_series(%{name: "Frieren"})

      parody1 =
        manga_fixture(%{
          title: "Frieren Doujin 1",
          series: ["frieren"],
          original_series_id: nil
        })

      parody2 =
        manga_fixture(%{
          title: "Frieren Doujin 2",
          series: ["Frieren"],
          original_series_id: nil
        })

      other =
        manga_fixture(%{
          title: "Naruto Doujin",
          series: ["naruto"],
          original_series_id: nil
        })

      _chapter =
        manga_fixture(%{
          title: "Frieren Official Ch 1",
          original_series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      parodies = Mangas.list_parodies_for_original_series(series)
      parody_ids = Enum.map(parodies, & &1.id)

      assert parody1.id in parody_ids
      assert parody2.id in parody_ids
      refute other.id in parody_ids
    end

    test "get_original_series_for_manga/1 returns matching series in database" do
      {:ok, series} = Mangas.create_original_series(%{name: "Evangelion"})

      parody =
        manga_fixture(%{
          title: "Eva Fan Comic",
          series: ["evangelion", "other_unhosted_series"]
        })

      assert [matched_series] = Mangas.get_original_series_for_manga(parody)
      assert matched_series.id == series.id
    end

    test "search_mangas with standalone_only: true excludes series chapters" do
      {:ok, series} = Mangas.create_original_series(%{name: "Bleach"})

      standalone = manga_fixture(%{title: "Bleach Doujin", original_series_id: nil})

      _chapter =
        manga_fixture(%{
          title: "Bleach Chapter 1",
          original_series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      results = Mangas.search_mangas("bleach", standalone_only: true)
      assert results == [standalone]
    end

    test "search_mangas with standalone_only: true keeps the chapters with a searched field value" do
      {:ok, series} = Mangas.create_original_series(%{name: "Bleach"})

      novel =
        manga_fixture(%{
          title: "Bleach Novel",
          type: "light_novel",
          tags: ["swords"],
          original_series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      _chapter =
        manga_fixture(%{
          title: "Bleach Chapter",
          type: "manga",
          original_series_id: series.id,
          chapter_number: Decimal.new("2")
        })

      search = fn query ->
        query |> Mangas.search_mangas(standalone_only: true) |> Enum.map(& &1.id)
      end

      assert search.("light_novel ") == [novel.id]
      assert search.("Light_Novel") == [novel.id]
      assert search.("swords") == [novel.id]
      assert search.("bleach light_novel") == [novel.id]
      assert search.("naruto light_novel") == []
      assert search.("light") == []
      assert search.("") == []
    end

    test "search_mangas with include_parodies: false excludes parodies" do
      standalone = manga_fixture(%{title: "Bleach Oneshot", series: []})
      _parody = manga_fixture(%{title: "Bleach Doujin", series: ["bleach"]})

      assert Mangas.search_mangas("bleach", include_parodies: false) == [standalone]
      assert length(Mangas.search_mangas("bleach")) == 2
    end

    test "list_mangas_by_field with include_parodies: false excludes parodies" do
      standalone = manga_fixture(%{title: "Oneshot", tags: ["swords"], series: []})
      _parody = manga_fixture(%{title: "Doujin", tags: ["swords"], series: ["bleach"]})

      assert Mangas.list_mangas_by_field("tag", "swords", include_parodies: false) == [standalone]
      assert length(Mangas.list_mangas_by_field("tag", "swords")) == 2
      assert Mangas.list_mangas(include_parodies: false) == [standalone]
    end

    test "exclude_tags leaves out the mangas with any of those tags" do
      clean = manga_fixture(%{title: "Clean Oneshot", tags: ["swords"]})
      _gore = manga_fixture(%{title: "Gore Oneshot", tags: ["swords", "gore"]})
      _bugs = manga_fixture(%{title: "Bug Oneshot", tags: ["bugs"]})
      opts = [exclude_tags: ["gore", "bugs"]]

      assert Mangas.list_mangas(opts) == [clean]
      assert Mangas.search_mangas("oneshot", opts) == [clean]
      assert Mangas.list_mangas_by_field("tag", "swords", opts) == [clean]
      assert Mangas.list_mangas_by_field("artist", "Akira Lane", opts) == [clean]
      assert length(Mangas.list_mangas(exclude_tags: [])) == 3
    end

    test "get_manga!/2 with exclude_tags raises for a blacklisted manga" do
      clean = manga_fixture(%{tags: ["swords"]})
      gore = manga_fixture(%{tags: ["gore"]})

      assert Mangas.get_manga!(clean.id, exclude_tags: ["gore"]).id == clean.id
      assert Mangas.get_manga!(gore.id).id == gore.id

      assert_raise Ecto.NoResultsError, fn ->
        Mangas.get_manga!(gore.id, exclude_tags: ["gore"])
      end
    end

    test "exclude_tags applies to original series chapters, parodies and counts" do
      {:ok, series} = Mangas.create_original_series(%{name: "chainsaw_man"})

      ch1 =
        manga_fixture(%{
          title: "Chapter 1",
          original_series_id: series.id,
          chapter_number: Decimal.new("1")
        })

      _ch2 =
        manga_fixture(%{
          title: "Chapter 2",
          tags: ["gore"],
          original_series_id: series.id,
          chapter_number: Decimal.new("2")
        })

      ch3 =
        manga_fixture(%{
          title: "Chapter 3",
          original_series_id: series.id,
          chapter_number: Decimal.new("3")
        })

      parody = manga_fixture(%{title: "Parody", series: ["chainsaw_man"]})

      _gore_parody =
        manga_fixture(%{title: "Gore Parody", tags: ["gore"], series: ["chainsaw_man"]})

      opts = [exclude_tags: ["gore"]]

      assert Mangas.get_adjacent_chapters(ch1, opts) == {nil, ch3}

      assert Enum.map(Mangas.list_chapters_for_original_series(series, opts), & &1.id) == [
               ch1.id,
               ch3.id
             ]

      assert Enum.map(Mangas.list_parodies_for_original_series(series, opts), & &1.id) == [
               parody.id
             ]

      assert %{chapter_count: 2, parody_count: 1, chapters: chapters} =
               Mangas.get_original_series_by_name!("chainsaw_man", opts)

      assert Enum.map(chapters, & &1.id) == [ch1.id, ch3.id]

      assert [%{chapter_count: 2, parody_count: 1}] =
               Mangas.list_original_series_with_counts(opts)

      assert [%{chapter_count: 2}] = Mangas.search_original_series("chainsaw", opts)

      assert [%{name: "chainsaw_man", manga_count: 1}] =
               Mangas.list_series_names_with_counts(opts)
    end

    test "series is normalized and does not create series" do
      manga =
        manga_fixture(%{
          series: ["Kanojo Okarishimasu", "N/A", "original", "kanojo okarishimasu"]
        })

      assert manga.series == ["kanojo_okarishimasu"]
      assert Mangas.list_original_series() == []
    end

    test "list_parodies_for_series/1 matches series names exactly" do
      {:ok, naruto} = Mangas.create_original_series(%{name: "Naruto"})
      {:ok, boruto} = Mangas.create_original_series(%{name: "Boruto Naruto Next Generations"})

      naruto_parody = manga_fixture(%{title: "Naruto Doujin", series: ["naruto"]})

      boruto_parody =
        manga_fixture(%{title: "Boruto Doujin", series: ["boruto naruto next generations"]})

      assert Enum.map(Mangas.list_parodies_for_original_series(naruto), & &1.id) == [
               naruto_parody.id
             ]

      assert Enum.map(Mangas.list_parodies_for_original_series(boruto), & &1.id) == [
               boruto_parody.id
             ]
    end

    test "parodies uploaded before the series exists are linked once it is created" do
      parody = manga_fixture(%{title: "Rental parody", series: ["kanojo okarishimasu"]})

      {:ok, series} = Mangas.create_original_series(%{name: "Kanojo Okarishimasu"})

      assert Enum.map(Mangas.list_parodies_for_original_series(series), & &1.id) == [parody.id]
    end

    test "an official chapter does not parody its own series" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto"})

      chapter =
        manga_fixture(%{
          title: "Chapter 5",
          original_series_id: series.id,
          chapter_number: Decimal.new("5"),
          series: ["Naruto", "Naruto!", "Bleach"]
        })

      assert chapter.series == ["bleach"]
      assert Mangas.list_parodies_for_original_series(series) == []
    end

    test "chapter_number requires a series" do
      assert {:error, changeset} =
               Mangas.create_manga(%{title: "Loose chapter", chapter_number: Decimal.new("5")})

      assert "requires an original series" in errors_on(changeset).chapter_number
    end

    test "the same chapter cannot be uploaded twice in the same language" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto"})
      chapter_attrs = %{original_series_id: series.id, chapter_number: Decimal.new("5")}

      manga_fixture(Map.merge(chapter_attrs, %{title: "Chapter 5", language: "english"}))

      assert {:error, changeset} =
               Mangas.create_manga(
                 Map.merge(chapter_attrs, %{title: "Chapter 5 again", language: "english"})
               )

      assert "already exists for this series and language" in errors_on(changeset).chapter_number

      assert {:ok, _spanish_chapter} =
               Mangas.create_manga(
                 Map.merge(chapter_attrs, %{title: "Capítulo 5", language: "español"})
               )
    end

    test "list_series_with_counts/0 counts chapters and parodies separately" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto"})

      manga_fixture(%{
        title: "Chapter 1",
        original_series_id: series.id,
        chapter_number: Decimal.new("1")
      })

      manga_fixture(%{
        title: "Chapter 2",
        original_series_id: series.id,
        chapter_number: Decimal.new("2")
      })

      manga_fixture(%{title: "Naruto Doujin", series: ["naruto"]})

      assert [%OriginalSeries{chapter_count: 2, parody_count: 1}] =
               Mangas.list_original_series_with_counts()

      assert %OriginalSeries{chapters: [_, _]} = Mangas.get_original_series_by_name!("naruto")
    end

    test "list_series_names_with_counts/0 groups parody names and links existing series" do
      {:ok, series} = Mangas.create_original_series(%{name: "Naruto"})

      manga_fixture(%{title: "Naruto Doujin 1", series: ["naruto"]})
      manga_fixture(%{title: "Crossover", series: ["naruto", "bleach"]})

      assert [
               %{name: "bleach", manga_count: 1, original_series: nil},
               %{name: "naruto", manga_count: 2, original_series: %OriginalSeries{id: series_id}}
             ] = Mangas.list_series_names_with_counts()

      assert series_id == series.id
    end

    test "series schema stores display_title, author, and status" do
      {:ok, series} =
        Mangas.create_original_series(%{
          name: "Spy Family",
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

  describe "list_field_values/2" do
    test "lists the values once per manga, without the empty ones" do
      manga_fixture(artists: ["Ana Ray", "Mina Fox"], circle: "Moon Press")
      manga_fixture(artists: ["Ana Ray"], circle: nil)

      assert Enum.sort(Mangas.list_field_values("artist")) == ["Ana Ray", "Ana Ray", "Mina Fox"]
      assert Mangas.list_field_values("circle") == ["Moon Press"]
    end

    test "leaves out the parodies and the excluded tags" do
      manga_fixture(type: "manga", tags: ["action"])
      manga_fixture(type: "doujinshi", series: ["naruto"])
      manga_fixture(type: "artbook", tags: ["gore"])

      assert Mangas.list_field_values("type", include_parodies: false, exclude_tags: ["gore"]) ==
               ["manga"]
    end
  end

  describe "original series alternative names" do
    setup do
      {:ok, series} =
        Mangas.create_original_series(%{
          name: "Rent-a-Girlfriend",
          alternative_names: [
            "Kanojo Okarishimasu",
            "",
            "kanojo okarishimasu",
            "rent-a-girlfriend"
          ]
        })

      %{series: series}
    end

    test "are normalized, deduplicated and leave out the main name", %{series: series} do
      assert series.alternative_names == ["kanojo_okarishimasu"]
    end

    test "link the parodies that use them", %{series: series} do
      by_name = manga_fixture(%{title: "By Name", series: ["rent-a-girlfriend"]})
      by_alternative = manga_fixture(%{title: "By Alternative", series: ["kanojo_okarishimasu"]})
      other = manga_fixture(%{title: "Other", series: ["naruto"]})

      parody_ids = series |> Mangas.list_parodies_for_original_series() |> Enum.map(& &1.id)

      assert by_name.id in parody_ids
      assert by_alternative.id in parody_ids
      refute other.id in parody_ids

      assert %{entries: entries} =
               Mangas.paginate_parodies_for_original_series(series, page: 1, per_page: 10)

      assert length(entries) == 2

      assert [%{parody_count: 2}] = Mangas.list_original_series_with_counts()

      assert [%OriginalSeries{id: id}] = Mangas.get_original_series_for_manga(by_alternative)
      assert id == series.id
    end

    test "find the series by name", %{series: series} do
      assert Mangas.get_original_series_by_name("Kanojo Okarishimasu").id == series.id
      assert Mangas.get_original_series_by_name("rent-a-girlfriend").id == series.id
      assert [%{id: id}] = Mangas.search_original_series("okarishimasu")
      assert id == series.id
    end

    test "attach the series to the series names parodies use", %{series: series} do
      manga_fixture(%{title: "By Alternative", series: ["kanojo_okarishimasu"]})

      assert [%{name: "kanojo_okarishimasu", original_series: %OriginalSeries{id: id}}] =
               Mangas.list_series_names_with_counts()

      assert id == series.id
    end

    test "can all be removed", %{series: series} do
      assert {:ok, updated} =
               Mangas.update_original_series(series, %{"alternative_names" => [""]})

      assert updated.alternative_names == []
    end

    test "match parodies however they write spaces and punctuation", %{series: series} do
      {:ok, series} =
        Mangas.update_original_series(series, %{
          "alternative_names" => ["Kanojo, Okarishimasu", "彼女、お借りします", "K-On!"]
        })

      assert series.alternative_names == ["kanojo,_okarishimasu", "彼女、お借りします", "k-on!"]

      parodies =
        for {title, name} <- [
              {"Spaced", "Kanojo Okarishimasu"},
              {"Dashed", "kanojo-okarishimasu"},
              {"Native", "彼女お借りします"},
              {"Main", "Rent a Girlfriend"},
              {"Bang", "k-on"}
            ],
            do: manga_fixture(%{title: title, series: [name]})

      other = manga_fixture(%{title: "Other", series: ["kanojo"]})

      parody_ids = series |> Mangas.list_parodies_for_original_series() |> Enum.map(& &1.id)

      assert Enum.sort(parody_ids) == parodies |> Enum.map(& &1.id) |> Enum.sort()
      refute other.id in parody_ids

      assert %{parody_count: 5} =
               Enum.find(Mangas.list_original_series_with_counts(), &(&1.id == series.id))

      assert Mangas.get_original_series_by_name("kanojo okarishimasu").id == series.id
      assert Mangas.get_original_series_by_name("Rent a Girlfriend!").id == series.id
      refute Mangas.get_original_series_by_name("!!")

      assert Enum.all?(
               Mangas.list_series_names_with_counts(),
               &(&1.name == "kanojo" or &1.original_series.id == series.id)
             )
    end

    test "drop the ones that only differ from another in punctuation", %{series: series} do
      {:ok, series} =
        Mangas.update_original_series(series, %{
          "alternative_names" => [
            "Kanojo, Okarishimasu",
            "Kanojo Okarishimasu",
            "Rent a girlfriend"
          ]
        })

      assert series.alternative_names == ["kanojo,_okarishimasu"]
    end

    test "are part of the title names a chapter may use", %{series: series} do
      assert OriginalSeries.title_names(series) == [
               "Rent-a-girlfriend",
               "rent-a-girlfriend",
               "kanojo okarishimasu"
             ]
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
        series: [],
        characters: ["Mika"],
        finished: true
      })

    {:ok, manga} = Mangas.create_manga(attrs)

    Mangas.get_manga!(manga.id)
  end
end
