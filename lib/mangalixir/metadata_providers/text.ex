defmodule Mangalixir.MetadataProviders.Text do
  @moduledoc """
  Text helpers shared by the metadata providers.
  """

  @doc """
  A synopsis as plain text: without HTML tags or BBCode, with its paragraphs.
  """
  def plain(nil), do: nil

  def plain(text) when is_binary(text) do
    text
    |> String.replace(~r{<br\s*/?>}i, "\n")
    |> String.replace(~r/<[^>]+>/, "")
    |> String.replace(~r/\[\/?[a-z]+(?:=[^\]]*)?\]/i, "")
    |> String.replace(~r/\r\n?/, "\n")
    |> String.replace(~r/\n{3,}/, "\n\n")
    |> String.trim()
    |> blank_to_nil()
  end

  @doc """
  The names joined by commas, or nil without names.
  """
  def join([]), do: nil
  def join(names), do: Enum.join(names, ", ")

  @doc """
  The present names, trimmed, each once.
  """
  def names(names) do
    names
    |> Enum.filter(&is_binary/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(text), do: text
end
