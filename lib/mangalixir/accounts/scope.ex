defmodule Mangalixir.Accounts.Scope do
  @moduledoc """
  The caller of a request: which user makes it, if any.
  """

  alias Mangalixir.Accounts.User

  defstruct user: nil

  @doc """
  Creates a scope for the given user.

  Returns nil if no user is given.

  ## Examples

      iex> for_user(%User{id: 1})
      %Scope{user: %User{id: 1}}

      iex> for_user(nil)
      nil

  """
  def for_user(%User{} = user) do
    %__MODULE__{user: user}
  end

  def for_user(nil), do: nil

  @doc """
  Returns true when the scope belongs to an admin user.

  ## Examples

      iex> admin?(%Scope{user: %User{role: :admin}})
      true

      iex> admin?(nil)
      false

  """
  def admin?(%__MODULE__{user: %User{role: :admin}}), do: true
  def admin?(_scope), do: false
end
