defmodule HitoFak.Accounts.Policy do
  @behaviour Bodyguard.Policy

  alias HitoFak.Accounts.User

  def authorize(:access_admin, %User{role: :admin}, _params), do: :ok
  def authorize(_action, _user, _params), do: :error
end
