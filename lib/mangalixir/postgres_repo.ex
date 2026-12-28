defmodule Mangalixir.PostgresRepo do
  @moduledoc """
  The PostgreSQL repository, see `Mangalixir.Repo`.
  """

  use Ecto.Repo,
    otp_app: :mangalixir,
    adapter: Ecto.Adapters.Postgres
end
