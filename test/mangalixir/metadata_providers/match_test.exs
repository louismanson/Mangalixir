defmodule Mangalixir.MetadataProviders.MatchTest do
  use ExUnit.Case, async: true

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.Match

  defp candidate(title, opts \\ []) do
    %Candidate{
      provider: "test",
      id: title,
      title: title,
      alternative_titles: Keyword.get(opts, :alternative_titles, []),
      artists: Keyword.get(opts, :artists, [])
    }
  end

  test "takes a gallery title with circle, language and translator as the same title" do
    sure = candidate("[Mina Circle (Mina Fox)] Neon Tide (Original) [English] [Group]")
    other = candidate("[Someone] Moon Drift")

    assert Match.best_match(%{title: "Neon Tide", artists: ["mina_fox"]}, [other, sure]) ==
             {:ok, sure}
  end

  test "matches an alternative title" do
    japanese = candidate("Shinkai no Uta", alternative_titles: ["Neon Tide"])

    assert {:ok, ^japanese} = Match.best_match(%{title: "Neon Tide", artists: []}, [japanese])
  end

  test "refuses a result whose artists are others" do
    stranger = candidate("Neon Tide", artists: ["Ana Ray"])

    assert Match.best_match(%{title: "Neon Tide", artists: ["mina_fox"]}, [stranger]) == :none
  end

  test "takes artists in any word order" do
    assert Match.artists_agree?(["masashi_kishimoto"], ["Kishimoto Masashi"])
    assert Match.artists_agree?([], ["Anyone"])
    refute Match.artists_agree?(["mina_fox"], ["Ana Ray"])
  end

  test "refuses a title that is only close" do
    assert Match.best_match(%{title: "Neon Tide", artists: []}, [candidate("Neon Tides of Mars")]) ==
             :none
  end

  test "refuses two different works with almost the same title" do
    first = candidate("Neon Tide 1")
    second = candidate("Neon Tide 2")

    assert Match.best_match(%{title: "Neon Tide", artists: []}, [first, second]) == :none
  end

  test "prefers the work whose own title matches over one with it as an alternative title" do
    naruto = candidate("Naruto", alternative_titles: ["NARUTO"])
    pilot = candidate("Naruto Pilot", alternative_titles: ["NARUTO"])

    assert {:ok, ^naruto} = Match.best_match(%{title: "Naruto", artists: []}, [pilot, naruto])
  end

  test "takes the first of several uploads of the same work" do
    english = candidate("[Mina Fox] Neon Tide [English]")
    raw = candidate("[Mina Fox] Neon Tide")

    assert {:ok, ^english} = Match.best_match(%{title: "Neon Tide", artists: []}, [english, raw])
  end

  test "has no match without results or a title" do
    assert Match.best_match(%{title: "Neon Tide", artists: []}, []) == :none
    assert Match.best_match(%{title: nil}, [candidate("Neon Tide")]) == :none
  end

  test "clean_title/1 drops what is between brackets" do
    assert Match.clean_title("[Circle (Artist)] Neon  Tide (Parody) [English]") == "Neon Tide"
    assert Match.clean_title(nil) == nil
  end
end
