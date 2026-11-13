defmodule Mangalixir.MetadataProviders.Candidate do
  @moduledoc """
  One result of a metadata provider: what the admin sees to pick it, and the
  `metadata` the app applies when it is picked. `thumbnail_url` is the image
  the admin page may show; `cover_url` the one the app downloads.
  """

  @enforce_keys [:provider, :id, :title]
  defstruct [
    :provider,
    :id,
    :url,
    :title,
    :cover_url,
    :thumbnail_url,
    :pages,
    :year,
    alternative_titles: [],
    artists: [],
    tags: [],
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          provider: String.t(),
          id: String.t(),
          url: String.t() | nil,
          title: String.t(),
          cover_url: String.t() | nil,
          thumbnail_url: String.t() | nil,
          pages: non_neg_integer() | nil,
          year: integer() | nil,
          alternative_titles: [String.t()],
          artists: [String.t()],
          tags: [String.t()],
          metadata: map()
        }
end
