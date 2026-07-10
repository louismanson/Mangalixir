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
                 kind: "series",
                 name: "Original Work"
               })

      assert field.name == "original_work"
    end
  end
end
