defmodule Mangalixir.LiteRepo do
  @moduledoc """
  The SQLite repository of the lite edition, see `Mangalixir.Repo`.
  """

  use Ecto.Repo,
    otp_app: :mangalixir,
    adapter: Ecto.Adapters.SQLite3
end
