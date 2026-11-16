defmodule Mangalixir.Repo do
  @moduledoc """
  The PostgreSQL repository of the app.
  """

  use Ecto.Repo,
    otp_app: :mangalixir,
    adapter: Ecto.Adapters.Postgres
end
