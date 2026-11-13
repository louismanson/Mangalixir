defmodule Mangalixir.SeedsTest do
  use Mangalixir.DataCase, async: true

  import Mangalixir.AccountsFixtures

  alias Mangalixir.MangaFields
  alias Mangalixir.Seeds

  describe "seed!/0" do
    test "populates manga field catalog values" do
      summary = Seeds.seed!()

      assert summary.manga_fields.requested > 0
      assert summary.manga_fields.inserted == summary.manga_fields.requested
      assert MangaFields.list_manga_fields("tag") |> Enum.any?(&(&1.name == "action"))
      assert MangaFields.list_manga_fields("tag") |> Enum.any?(&(&1.name == "female:glasses"))
      assert MangaFields.list_manga_fields("tag") |> Enum.any?(&(&1.name == "slice_of_life"))
      assert MangaFields.list_manga_fields("type") |> Enum.any?(&(&1.name == "manga"))
      assert MangaFields.list_manga_fields("language") |> Enum.any?(&(&1.name == "español"))
    end

    test "does not duplicate manga fields when run repeatedly" do
      first_summary = Seeds.seed!()
      second_summary = Seeds.seed!()

      assert first_summary.manga_fields.inserted == first_summary.manga_fields.requested
      assert second_summary.manga_fields.inserted == 0
      assert length(MangaFields.list_manga_fields()) == first_summary.manga_fields.requested
    end
  end

  describe "seed_new_install!/0" do
    test "seeds a database with no users" do
      summary = Seeds.seed_new_install!()

      assert summary.manga_fields.inserted == summary.manga_fields.requested
    end

    test "leaves an installed database as it is" do
      user = user_fixture()

      assert Seeds.seed_new_install!() == :already_installed
      assert MangaFields.list_manga_fields() == []
      assert Repo.reload!(user) == user
    end
  end
end
