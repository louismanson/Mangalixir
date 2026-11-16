defmodule Mangalixir.Accounts.Policy do
  @moduledoc """
  Authorization rules for account-owned actions.
  """

  @behaviour Bodyguard.Policy

  alias Mangalixir.Accounts.User

  @doc """
  Only admins may enter the admin.

  ## Examples

      iex> authorize(:access_admin, %User{role: :admin}, %{})
      :ok

      iex> authorize(:access_admin, %User{role: :user}, %{})
      :error

  """
  def authorize(:access_admin, %User{role: :admin}, _params), do: :ok
  def authorize(_action, _user, _params), do: :error
end
