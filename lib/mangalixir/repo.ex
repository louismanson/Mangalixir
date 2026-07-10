defmodule Mangalixir.Repo do
  use Ecto.Repo,
    otp_app: :mangalixir,
    adapter: Ecto.Adapters.Postgres
end
