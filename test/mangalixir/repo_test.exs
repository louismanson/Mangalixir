defmodule Mangalixir.RepoTest do
  use ExUnit.Case, async: false

  alias Mangalixir.Repo

  setup do
    previous = Application.get_env(:mangalixir, :repo)
    on_exit(fn -> restore(previous) end)
  end

  defp restore(nil), do: Application.delete_env(:mangalixir, :repo)
  defp restore(previous), do: Application.put_env(:mangalixir, :repo, previous)

  test "calls the repository of the settings" do
    Application.put_env(:mangalixir, :repo, %{adapter: Mangalixir.FakeRepo})

    assert Repo.all(:mangas) == {:fake_all, :mangas, []}
    assert Repo.get(:mangas, 12, timeout: 5) == {:fake_get, :mangas, 12, [timeout: 5]}
  end

  test "every function it offers exists in the repositories" do
    offered = Repo.__info__(:functions)

    assert offered -- Mangalixir.PostgresRepo.__info__(:functions) == []
    assert offered -- Mangalixir.LiteRepo.__info__(:functions) == []
  end
end
