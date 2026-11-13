defmodule Mangalixir.MangaImports.MetadataTest do
  use ExUnit.Case, async: true

  alias Mangalixir.MangaImports.Metadata

  describe "parse_folder_name/1" do
    test "reads the artist, title and id" do
      assert Metadata.parse_folder_name("[Mina Fox] Neon Tide (123) [English]") == %{
               artists: ["Mina Fox"],
               title: "Neon Tide",
               id: 123
             }
    end

    test "reads the artist and title without an id" do
      assert Metadata.parse_folder_name("[Mina Fox] Neon Tide") == %{
               artists: ["Mina Fox"],
               title: "Neon Tide"
             }
    end

    test "reads a chapter folder" do
      assert %{chapter_number: chapter, chapter_folder_title: "Capítulo 12.5"} =
               Metadata.parse_folder_name("Capítulo 12.5")

      assert Decimal.equal?(chapter, Decimal.new("12.5"))
    end

    test "takes any other name as the title" do
      assert Metadata.parse_folder_name("  Loose Pages ") == %{title: "Loose Pages"}
      assert Metadata.parse_folder_name("   ") == %{}
    end
  end

  describe "parse_chapter_number/1" do
    test "reads the chapter markers, at the start of a word" do
      for {text, number} <- [
            {"Chapter 5", "5"},
            {"chapter5", "5"},
            {"Ch.12.5", "12.5"},
            {"Naruto - Ch 700", "700"},
            {"Cap. 3", "3"},
            {"Capítulo 4", "4"},
            {"c005", "5"},
            {"#6", "6"},
            {"Ep 7", "7"},
            {"Episodio 8", "8"},
            {"第9話", "9"},
            {"Vol 2", "2"},
            {"Vol 2 Ch 11", "11"},
            {"007", "7"}
          ] do
        assert Decimal.equal?(Metadata.parse_chapter_number(text), Decimal.new(number)), text
      end
    end

    test "is nil without a chapter marker" do
      for text <- ["Watch 3", "Epic 5", "Capitán 2", "Naruto 001", "Extras", nil] do
        assert Metadata.parse_chapter_number(text) == nil, inspect(text)
      end
    end
  end

  describe "parse_series_chapter_number/2" do
    test "takes the last number out of the series names and the brackets" do
      names = ["Kaiju No. 8"]

      assert Decimal.equal?(Metadata.parse_series_chapter_number("Naruto 001 [Group]", []), 1)
      assert Decimal.equal?(Metadata.parse_series_chapter_number("Kaiju No. 8 - 012", names), 12)
      assert Decimal.equal?(Metadata.parse_series_chapter_number("Ch 3 (2019)", names), 3)
      assert Metadata.parse_series_chapter_number("Kaiju No. 8 Extra", names) == nil
      assert Metadata.parse_series_chapter_number("Extra (2019)", names) == nil
    end
  end

  describe "parse_info_text/1" do
    test "reads keys case-insensitively and skips blank and N/A values" do
      text = """
      Gallery ID: 42
      TITLE: Sea Glass
      Artists: Ana Ray, N/A,  Lio
      Groups:
      Finished: yes
      Unknown: value
      not a pair
      """

      assert Metadata.parse_info_text(text) == %{
               id: 42,
               title: "Sea Glass",
               artists: ["Ana Ray", "Lio"],
               finished: true
             }
    end

    test "reads the chapter" do
      assert %{chapter_number: chapter} = Metadata.parse_info_text("Chapter: 7")
      assert Decimal.equal?(chapter, 7)
      assert %{chapter_number: _chapter} = Metadata.parse_info_text("Capítulo: Cap. 7")
      assert Metadata.parse_info_text("Chapter: N/A") == %{}
    end

    test "is empty without a text" do
      assert Metadata.parse_info_text(nil) == %{}
    end
  end

  test "image_file?/1 takes the page extensions in any case" do
    assert Metadata.image_file?("01.PNG")
    assert Metadata.image_file?("cover.webp")
    refute Metadata.image_file?("info.txt")
    refute Metadata.image_file?(nil)
  end
end
