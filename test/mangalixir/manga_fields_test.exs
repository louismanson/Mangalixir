defmodule Mangalixir.MangaFieldsTest do
  use Mangalixir.DataCase, async: true

  alias Mangalixir.MangaFields

  describe "create_manga_field/1" do
    test "normalizes catalog field names for stable querying" do
      assert {:ok, field} =
               MangaFields.create_manga_field(%{
                 kind: "tag",
                 name: " Female: Big Glasses "
               })

      assert field.name == "female:big_glasses"
    end

    test "stores field names in lowercase with underscores" do
      assert {:ok, field} =
               MangaFields.create_manga_field(%{
                 kind: "character",
                 name: "Chizuru Ichinose"
               })

      assert field.name == "chizuru_ichinose"
    end

    test "series are not a manga field kind" do
      assert {:error, changeset} =
               MangaFields.create_manga_field(%{kind: "series", name: "Naruto"})

      assert "is invalid" in errors_on(changeset).kind
    end
  end
end
