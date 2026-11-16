defmodule Mangalixir.MetadataProviders.Bangumi do
  @moduledoc """
  Original series metadata from the Bangumi API, strong on Japanese works.
  It searches the books and reads the author from the infobox of a subject.
  Bangumi has no publishing status, so it leaves the status as it is.
  """
  @behaviour Mangalixir.MetadataProviders.Provider

  alias Mangalixir.MetadataProviders.Candidate
  alias Mangalixir.MetadataProviders.HTTP
  alias Mangalixir.MetadataProviders.Text

  @search_url "https://api.bgm.tv/v0/search/subjects"
  @book_type 1
  @author_keys ["作者", "原作", "作画"]

  @impl true
  def name, do: "bangumi"

  @impl true
  def label, do: "Bangumi"

  @impl true
  def kind, do: :series

  @impl true
  def search(%{title: title}) do
    case HTTP.post(@search_url,
           params: [limit: 5],
           json: %{keyword: title, filter: %{type: [@book_type]}}
         ) do
      {:ok, %{"data" => data}} when is_list(data) -> {:ok, Enum.map(data, &candidate/1)}
      {:ok, _body} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  defp candidate(subject) do
    title = subject["name_cn"] |> present() || subject["name"] || ""
    authors = authors(subject)
    cover = get_in(subject, ["images", "large"]) |> present()

    %Candidate{
      provider: name(),
      id: to_string(subject["id"]),
      url: "https://bgm.tv/subject/#{subject["id"]}",
      title: title,
      alternative_titles:
        Enum.reject([subject["name"], subject["name_cn"]], &(&1 in [nil, "", title])),
      artists: authors,
      cover_url: cover,
      thumbnail_url: get_in(subject, ["images", "common"]) |> present() || cover,
      year: year(subject["date"]),
      metadata: %{
        display_title: title,
        author: Text.join(authors),
        description: Text.plain(subject["summary"]),
        status: nil,
        cover_url: cover,
        alternative_names: Text.names([subject["name"], subject["name_cn"]])
      }
    }
  end

  defp authors(subject) do
    subject
    |> Map.get("infobox", [])
    |> List.wrap()
    |> Enum.filter(&(&1["key"] in @author_keys))
    |> Enum.flat_map(&infobox_values(&1["value"]))
    |> Enum.uniq()
  end

  defp infobox_values(value) when is_binary(value), do: [value]
  defp infobox_values(values) when is_list(values), do: Enum.flat_map(values, &infobox_values/1)
  defp infobox_values(%{"v" => value}), do: infobox_values(value)
  defp infobox_values(_value), do: []

  defp year(<<year::binary-size(4), _rest::binary>>) do
    case Integer.parse(year) do
      {year, ""} -> year
      _invalid -> nil
    end
  end

  defp year(_date), do: nil

  defp present(value) when value in [nil, ""], do: nil
  defp present(value), do: value
end
