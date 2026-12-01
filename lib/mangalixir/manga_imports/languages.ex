defmodule Mangalixir.MangaImports.Languages do
  @moduledoc """
  The names of the languages the metadata of an archive gives by their code.
  """

  @languages %{
    "ar" => "arabic",
    "de" => "german",
    "en" => "english",
    "es" => "spanish",
    "fr" => "french",
    "id" => "indonesian",
    "it" => "italian",
    "ja" => "japanese",
    "ko" => "korean",
    "nl" => "dutch",
    "pl" => "polish",
    "pt" => "portuguese",
    "pt-br" => "brazilian portuguese",
    "ru" => "russian",
    "th" => "thai",
    "tr" => "turkish",
    "uk" => "ukrainian",
    "vi" => "vietnamese",
    "zh" => "chinese"
  }

  @undetermined ~w(und mul zxx)

  @doc """
  The name of a language code, in a list, or the code itself when it is not
  known. A code with a region takes the name of its language when the region
  has none of its own.

  ## Examples

      iex> names("pt-BR")
      ["brazilian portuguese"]

      iex> names("en-US")
      ["english"]

      iex> names("eo")
      ["eo"]

      iex> names("")
      []

  """
  def names(code) when is_binary(code) do
    code
    |> String.trim()
    |> String.downcase()
    |> String.replace("_", "-")
    |> code_names()
  end

  defp code_names(code) when code in ["" | @undetermined], do: []

  defp code_names(code) do
    [language | _region] = String.split(code, "-")

    [Map.get(@languages, code) || Map.get(@languages, language) || code]
  end
end
