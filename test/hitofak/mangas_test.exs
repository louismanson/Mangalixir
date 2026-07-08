defmodule HitoFak.MangasTest do
  use HitoFak.DataCase, async: true

  alias HitoFak.Mangas
  alias HitoFak.Mangas.Manga

  describe "mangas" do
    @valid_attrs %{
      title: "Dawn Runner",
      artists: ["Akira Lane"],
      description: "A short manga.",
      circle: "Moon Press",
      tags: ["action", "sci-fi"],
      type: "manga",
      language: "english",
      files: ["/uploads/page-1.jpg", "/uploads/page-2.jpg"],
      parodys: ["Original"],
      characters: ["Mika"]
    }

    @update_attrs %{
      title: "Night Runner",
      artists: ["Nora Ink"],
      description: "Updated.",
      circle: "Sun Press",
      tags: ["drama"],
      type: "doujinshi",
      language: "spanish",
      files: ["/uploads/updated-page-1.jpg"],
      parodys: ["Another Story"],
      characters: ["Ren"]
    }

    @invalid_attrs %{title: nil}

    test "list_mangas/0 returns all mangas" do
      manga = manga_fixture()

      assert Mangas.list_mangas() == [manga]
    end

    test "get_manga!/1 returns the manga with ordered files" do
      manga = manga_fixture(%{files: ["/images/1.jpg", "/images/2.jpg"]})

      found_manga = Mangas.get_manga!(manga.id)

      assert found_manga.id == manga.id
      assert found_manga.files == ["/images/1.jpg", "/images/2.jpg"]
    end

    test "create_manga/1 with valid data creates a manga" do
      assert {:ok, %Manga{} = manga} = Mangas.create_manga(@valid_attrs)
      assert manga.title == "Dawn Runner"
      assert manga.artists == ["Akira Lane"]
      assert manga.description == "A short manga."
      assert manga.circle == "Moon Press"
      assert manga.tags == ["action", "sci-fi"]
      assert manga.type == "manga"
      assert manga.language == "english"
      assert manga.files == ["/uploads/page-1.jpg", "/uploads/page-2.jpg"]
      assert manga.parodys == ["Original"]
      assert manga.characters == ["Mika"]
    end

    test "create_manga/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Mangas.create_manga(@invalid_attrs)
    end

    test "update_manga/2 with valid data updates the manga" do
      manga = manga_fixture()

      assert {:ok, %Manga{} = manga} = Mangas.update_manga(manga, @update_attrs)
      assert manga.title == "Night Runner"
      assert manga.artists == ["Nora Ink"]
      assert manga.description == "Updated."
      assert manga.circle == "Sun Press"
      assert manga.tags == ["drama"]
      assert manga.type == "doujinshi"
      assert manga.language == "spanish"
      assert manga.files == ["/uploads/updated-page-1.jpg"]
      assert manga.parodys == ["Another Story"]
      assert manga.characters == ["Ren"]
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
  end

  defp manga_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        title: "Dawn Runner",
        artists: ["Akira Lane"],
        description: "A short manga.",
        circle: "Moon Press",
        tags: ["action"],
        type: "manga",
        language: "english",
        files: ["/uploads/page-1.jpg"],
        parodys: ["Original"],
        characters: ["Mika"]
      })

    {:ok, manga} = Mangas.create_manga(attrs)

    manga
  end
end
