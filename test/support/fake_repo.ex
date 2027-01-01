defmodule Mangalixir.FakeRepo do
  @moduledoc """
  A repository that returns the call it got.
  """

  @doc """
  Returns the call.
  """
  def all(query, opts), do: {:fake_all, query, opts}

  @doc """
  Returns the call.
  """
  def get(queryable, id, opts), do: {:fake_get, queryable, id, opts}
end
