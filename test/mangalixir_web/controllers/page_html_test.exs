defmodule MangalixirWeb.PageHTMLTest do
  use ExUnit.Case, async: true

  alias Mangalixir.Mangas.Manga
  alias MangalixirWeb.PageHTML

  describe "language_flag_emoji/1" do
    test "matches language names regardless of case, accents and spacing" do
      assert PageHTML.language_flag_emoji("english") == "🇺🇸"
      assert PageHTML.language_flag_emoji("Español") == "🇲🇽"
      assert PageHTML.language_flag_emoji(" espanol ") == "🇲🇽"
      assert PageHTML.language_flag_emoji("Español  Latino") == "🇲🇽"
      assert PageHTML.language_flag_emoji("Japonés") == "🇯🇵"
    end

    test "matches native names and ISO codes" do
      assert PageHTML.language_flag_emoji("한국어") == "🇰🇷"
      assert PageHTML.language_flag_emoji("pt-BR") == "🇧🇷"
      assert PageHTML.language_flag_emoji("ko") == "🇰🇷"
    end

    test "uses American flags unless the European variant is named" do
      assert PageHTML.language_flag_emoji("Portugués") == "🇧🇷"
      assert PageHTML.language_flag_emoji("en-GB") == "🇬🇧"
      assert PageHTML.language_flag_emoji("Castellano") == "🇪🇸"
      assert PageHTML.language_flag_emoji("pt-PT") == "🇵🇹"
    end

    test "returns nil for unknown or missing languages" do
      assert PageHTML.language_flag_emoji("klingon") == nil
      assert PageHTML.language_flag_emoji("") == nil
      assert PageHTML.language_flag_emoji(nil) == nil
    end
  end

  describe "manga_kind_badge_class/1" do
    test "colors official chapters and doujinshi" do
      assert PageHTML.manga_kind_badge_class(%Manga{original_series_id: 1, type: "doujinshi"}) ==
               "badge-series"

      assert PageHTML.manga_kind_badge_class(%Manga{type: "doujinshi"}) == "badge-doujinshi"
      assert PageHTML.manga_kind_badge_class(%Manga{type: " Doujinshi "}) == "badge-doujinshi"
      assert PageHTML.manga_kind_badge_class(%Manga{type: "manga"}) == nil
      assert PageHTML.manga_kind_badge_class(%Manga{type: nil}) == nil
    end

    test "puts a heart on doujinshi only" do
      assert PageHTML.manga_kind_badge_icon(%Manga{type: "Doujinshi"}) == "hero-heart-micro"

      assert PageHTML.manga_kind_badge_icon(%Manga{original_series_id: 1, type: "doujinshi"}) ==
               nil

      assert PageHTML.manga_kind_badge_icon(%Manga{type: "manga"}) == nil
    end
  end

  describe "delete_manga_confirmation/1" do
    test "names the manga and says its uploaded pages go too" do
      text = PageHTML.delete_manga_confirmation(%Manga{id: 7, title: "my doujin"})

      assert text =~ "“My Doujin”"
      assert text =~ "pages uploaded for it"
      refute text =~ "mangas/7"
    end

    test "warns that a scanned folder is deleted from disk and how to keep it" do
      text =
        PageHTML.delete_manga_confirmation(%Manga{
          id: 7,
          title: "naruto",
          chapter_number: Decimal.new(5),
          source_path: "Naruto/Chapter 5"
        })

      assert text =~ "Chapter 5"
      assert text =~ "original folder in the library, Naruto/Chapter 5"
      assert text =~ "move it out of the library"
    end

    test "calls a scanned archive an archive" do
      text =
        PageHTML.delete_manga_confirmation(%Manga{id: 7, title: "x", source_path: "Naruto/5.cbz"})

      assert text =~ "original archive in the library, Naruto/5.cbz"
    end
  end

  describe "chapter_number_text/1" do
    test "drops the decimal from whole chapter numbers" do
      assert PageHTML.chapter_number_text(Decimal.new("1.0")) == "1"
      assert PageHTML.chapter_number_text(Decimal.new("10.0")) == "10"
      assert PageHTML.chapter_number_text(Decimal.new("120")) == "120"
    end

    test "keeps the decimal when the chapter has one" do
      assert PageHTML.chapter_number_text(Decimal.new("10.5")) == "10.5"
      assert PageHTML.chapter_number_text(Decimal.new("0.5")) == "0.5"
    end
  end

  describe "chapter_label/1" do
    test "treats imported default titles with either number form as default" do
      chapter = %{chapter_number: Decimal.new("3.0"), title: "Capítulo 3.0"}
      assert PageHTML.chapter_label(chapter) == "Chapter 3"

      assert PageHTML.chapter_label(%{chapter | title: "Capítulo 3"}) == "Chapter 3"
    end

    test "shows titles that already end with the chapter number as they are" do
      chapter = %{chapter_number: Decimal.new("5.0"), title: "Naruto 5"}
      assert PageHTML.chapter_label(chapter) == "Naruto 5"
    end

    test "splits the trailing chapter number off so only the name is truncated" do
      chapter = %{chapter_number: Decimal.new("12"), title: "kaguya-sama_wa_kokurasetai 12"}
      assert PageHTML.chapter_label_parts(chapter) == {"Kaguya-sama Wa Kokurasetai", "12"}

      assert PageHTML.chapter_label_parts(%{chapter | title: "Capítulo 12"}) ==
               {"Chapter", "12"}

      assert PageHTML.chapter_label_parts(%{chapter | title: "the_finale"}) ==
               {"Chapter 12 - The Finale", nil}

      assert PageHTML.chapter_label_parts(%{chapter_number: nil, title: "Dawn Runner"}) ==
               {"Dawn Runner", nil}
    end

    test "appends custom titles" do
      chapter = %{chapter_number: Decimal.new("4.5"), title: "the_finale"}
      assert PageHTML.chapter_label(chapter) =~ ~r/^Chapter 4\.5 - /
    end
  end
end
