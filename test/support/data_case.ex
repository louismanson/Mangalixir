defmodule Mangalixir.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  You may define functions here to be used as helpers in
  your tests.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use Mangalixir.DataCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      alias Mangalixir.Repo

      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import Mangalixir.DataCase
    end
  end

  setup tags do
    Mangalixir.DataCase.setup_sandbox(tags)
    :ok
  end

  @doc """
  Sets up the sandbox based on the test tags.
  """
  def setup_sandbox(tags) do
    [repo] = Application.fetch_env!(:mangalixir, :ecto_repos)
    pid = Sandbox.start_owner!(repo, shared: not tags[:async])
    on_exit(fn -> Sandbox.stop_owner(pid) end)
    stub_metadata_providers(&unavailable/1)
  end

  @doc """
  Answers the requests to the metadata providers with `fun`, a plug
  function. By default every provider is unavailable, so a test reaches no site.
  """
  def stub_metadata_providers(fun), do: Req.Test.stub(Mangalixir.MetadataProviders.HTTP, fun)

  defp unavailable(conn), do: Plug.Conn.send_resp(conn, 503, "")

  @doc """
  A helper that transforms changeset errors into a map of messages.

      assert {:error, changeset} = Accounts.create_user(%{password: "short"})
      assert "password is too short" in errors_on(changeset).password
      assert %{password: ["password is too short"]} = errors_on(changeset)

  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
