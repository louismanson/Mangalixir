defmodule Mangalixir.MetadataProviders.Match do
  @moduledoc """
  Decides whether a provider result is surely the manga or series the app
  looked for, so its metadata can be applied without asking the admin.

  A candidate is a sure match when its title, or one of its alternative
  titles, is almost the same as the one looked for, its artists don't
  contradict the known ones, and no other work in the results comes close.
  Several uploads of the same work, such as translations, don't count as
  close: they share the title.
  """

  @sure_score 0.92
  @margin 0.03
  @bracketed ~r/\[[^\]]*\]|\([^)]*\)|\{[^}]*\}/u
  @not_word ~r/[^\p{L}\p{N}]+/u

  @doc """
  The sure match among `candidates` for `query`, or `:none`.
  """
  def best_match(%{title: title} = query, candidates) when is_binary(title) do
    wanted = normalize(title)

    candidates
    |> Enum.map(&ranked(&1, wanted))
    |> Enum.sort_by(& &1.scores, :desc)
    |> sure_match(Map.get(query, :artists, []))
  end

  def best_match(_query, _candidates), do: :none

  # `scores` is the best score over all the titles, then the score of the
  # candidate's own title, which breaks ties made by alternative titles.
  defp ranked(candidate, wanted) do
    [title | alternatives] =
      Enum.map([candidate.title | candidate.alternative_titles], &normalize/1)

    title_score = String.jaro_distance(wanted, title)

    score =
      alternatives
      |> Enum.reject(&(&1 == ""))
      |> Enum.map(&String.jaro_distance(wanted, &1))
      |> Enum.max(fn -> 0.0 end)
      |> max(title_score)

    %{candidate: candidate, title: title, scores: {score, title_score}}
  end

  defp sure_match([%{scores: {score, _title_score}, candidate: candidate} = top | rest], artists) do
    {score >= @sure_score, artists_agree?(artists, candidate.artists), clear?(top, rest)}
    |> sure_result(candidate)
  end

  defp sure_match([], _artists), do: :none

  defp sure_result({true, true, true}, candidate), do: {:ok, candidate}
  defp sure_result(_checks, _candidate), do: :none

  # No other work comes close. Uploads of the same work share the title, so
  # they don't count.
  defp clear?(%{title: title, scores: {score, title_score}}, rest) do
    rest
    |> Enum.reject(&(&1.title == title))
    |> Enum.all?(fn %{scores: {other_score, other_title_score}} ->
      score - other_score >= @margin or title_score - other_title_score >= @margin
    end)
  end

  @doc """
  True unless both sides name artists and none of them is the same. Names
  match in any word order, as `Kishimoto Masashi` and `masashi_kishimoto`.
  """
  def artists_agree?([], _candidate_artists), do: true
  def artists_agree?(_artists, []), do: true

  def artists_agree?(artists, candidate_artists) do
    artists
    |> MapSet.new(&artist_key/1)
    |> MapSet.disjoint?(MapSet.new(candidate_artists, &artist_key/1))
    |> Kernel.not()
  end

  defp artist_key(name) do
    name
    |> normalize()
    |> String.split()
    |> Enum.sort()
  end

  @doc """
  A title without what is between brackets, such as the circle, the language
  or the translator of a gallery title, keeping its case.
  """
  def clean_title(nil), do: nil

  def clean_title(title) do
    title
    |> String.replace(@bracketed, " ")
    |> String.split()
    |> Enum.join(" ")
  end

  @doc """
  A title reduced to its words: lowercase, without what is between brackets
  and without punctuation.
  """
  def normalize(nil), do: ""

  def normalize(title) do
    title
    |> String.downcase()
    |> String.replace(@bracketed, " ")
    |> String.replace(@not_word, " ")
    |> String.trim()
  end
end
