defmodule HitoFak.Repo do
  use Ecto.Repo,
    otp_app: :hitofak,
    adapter: Ecto.Adapters.Postgres
end
