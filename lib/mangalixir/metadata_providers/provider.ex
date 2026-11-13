defmodule Mangalixir.MetadataProviders.Provider do
  @moduledoc """
  A site the app asks for the metadata of a manga or of an original series.

  A provider of `:manga` kind returns candidates whose `metadata` has the
  shape `Mangalixir.MangaImports.Metadata.apply/2` takes. One of `:series` kind
  returns `display_title`, `author`, `description`, `status` and `cover_url`.

  A provider that blocks the app, for example behind a bot check, returns
  `{:error, :unavailable}`; the app never tries to get around it.
  """

  alias Mangalixir.MetadataProviders.Candidate

  @type query :: %{title: String.t(), artists: [String.t()]}

  @doc "The name stored with the metadata and in the settings, such as `ehentai`."
  @callback name() :: String.t()

  @doc "The name shown to the admin."
  @callback label() :: String.t()

  @callback kind() :: :manga | :series

  @callback search(query()) :: {:ok, [Candidate.t()]} | {:error, :unavailable | term()}
end
