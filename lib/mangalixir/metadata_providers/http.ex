defmodule Mangalixir.MetadataProviders.HTTP do
  @moduledoc """
  The HTTP client of the metadata providers. It names the app in its
  user agent, waits between requests so the sites aren't flooded, and turns a
  refusal (403, 429, 503 or a bot check page) into `{:error, :unavailable}`.

  `config :mangalixir, :metadata_req_options` adds `Req` options, such as the
  `Req.Test` plug of the tests, and `:metadata_request_interval_ms` sets the
  wait before each request.
  """

  @version Mix.Project.config()[:version]
  @challenge_markers ["<title>Just a moment", "cf-browser-verification", "challenge-platform"]

  @doc """
  The body of a GET request. Takes `Req` options.

  ## Examples

      iex> get("https://api.mangadex.org/manga", params: [title: "One Piece"])
      {:ok, %{"data" => [...]}}

      iex> get("https://blocked.example.com")
      {:error, :unavailable}

  """
  def get(url, opts \\ []), do: request([method: :get, url: url] ++ opts)

  @doc """
  The body of a POST request. Takes `Req` options.

  ## Examples

      iex> post("https://graphql.anilist.co", json: %{query: query})
      {:ok, %{"data" => %{...}}}

  """
  def post(url, opts \\ []), do: request([method: :post, url: url] ++ opts)

  defp request(opts) do
    :mangalixir
    |> Application.get_env(:metadata_request_interval_ms, 1500)
    |> Process.sleep()

    [
      headers: [{"user-agent", "Mangalixir/#{@version}"}],
      receive_timeout: 15_000,
      retry: :transient,
      max_retries: 2
    ]
    |> Keyword.merge(opts)
    |> Keyword.merge(Application.get_env(:mangalixir, :metadata_req_options, []))
    |> Req.request()
    |> response()
  end

  defp response({:ok, %Req.Response{status: 200, body: body}}) when is_binary(body) do
    case String.contains?(body, @challenge_markers) do
      true -> {:error, :unavailable}
      false -> {:ok, body}
    end
  end

  defp response({:ok, %Req.Response{status: 200, body: body}}), do: {:ok, body}

  defp response({:ok, %Req.Response{status: status}}) when status in [403, 429, 503],
    do: {:error, :unavailable}

  defp response({:ok, %Req.Response{status: status}}), do: {:error, {:http_status, status}}
  defp response({:error, _exception}), do: {:error, :unavailable}
end
