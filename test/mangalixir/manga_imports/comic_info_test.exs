defmodule Mangalixir.MangaImports.ComicInfoTest do
  use ExUnit.Case, async: true

  alias Mangalixir.MangaImports.ComicInfo

  test "reads the metadata of a ComicInfo.xml" do
    xml = """
    <?xml version="1.0" encoding="utf-8"?>
    <ComicInfo xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
      <Title>Neon &amp; Tide</Title>
      <Series>Neon</Series>
      <Number>5.5</Number>
      <Summary><![CDATA[A <b>short</b> story.]]></Summary>
      <Writer>Mina Fox</Writer>
      <Penciller>Mina Fox, Ana Ray</Penciller>
      <Teams>Fox Den</Teams>
      <Genre>Comedy, Romance</Genre>
      <Tags>female:glasses, N/A</Tags>
      <Characters>Rin</Characters>
      <LanguageISO>ja</LanguageISO>
    </ComicInfo>
    """

    assert ComicInfo.parse(xml) == %{
             title: "Neon & Tide",
             description: "A <b>short</b> story.",
             chapter_number: Decimal.new("5.5"),
             artists: ["Mina Fox", "Ana Ray"],
             groups: ["Fox Den"],
             tags: ["Comedy", "Romance", "female:glasses"],
             characters: ["Rin"],
             language: ["japanese"]
           }
  end

  test "keeps a language code it doesn't know and skips empty elements" do
    xml = "<ComicInfo><Title/><Writer></Writer><LanguageISO>xx</LanguageISO></ComicInfo>"

    assert ComicInfo.parse(xml) == %{language: ["xx"]}
  end

  test "reads nothing from a file without metadata" do
    assert ComicInfo.parse("<ComicInfo />") == %{}
    assert ComicInfo.parse(nil) == %{}
  end
end
