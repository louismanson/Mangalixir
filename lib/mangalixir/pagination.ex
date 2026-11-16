defmodule Mangalixir.Pagination do
  @moduledoc """
  Offset pagination for ordered Ecto queries.
  """

  import Ecto.Query, only: [exclude: 2, limit: 2, offset: 2]

  alias Mangalixir.Repo

  defstruct entries: [], total: 0, page: 1, total_pages: 1, per_page: 1

  @doc """
  One page of `query`, which must already be ordered.

  Takes `:per_page`, and `:page`, which defaults to the first. Pages past
  the end land on the last one, and an empty query still has one empty page.

  ## Examples

      iex> paginate(from(m in Manga, order_by: m.id), per_page: 24, page: 2)
      %Pagination{entries: [%Manga{}, ...], page: 2, per_page: 24, total: 60, total_pages: 3}

  """
  def paginate(query, opts) do
    per_page = Keyword.fetch!(opts, :per_page)
    total = query |> exclude(:order_by) |> Repo.aggregate(:count)
    total_pages = max(ceil(total / per_page), 1)
    page = opts |> Keyword.get(:page, 1) |> max(1) |> min(total_pages)

    entries =
      query
      |> limit(^per_page)
      |> offset(^((page - 1) * per_page))
      |> Repo.all()

    %__MODULE__{
      entries: entries,
      total: total,
      page: page,
      total_pages: total_pages,
      per_page: per_page
    }
  end
end
