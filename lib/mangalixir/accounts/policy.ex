defmodule Mangalixir.Accounts.Policy do
  @moduledoc """
  Authorization rules for account-owned actions.
  """

  @behaviour Bodyguard.Policy

  alias Mangalixir.Accounts.User

  def authorize(:access_admin, %User{role: :admin}, _params), do: :ok
  def authorize(_action, _user, _params), do: :error
end
