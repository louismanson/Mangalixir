exclude =
  case Mangalixir.Library.Pdf.available?() do
    true -> []
    false -> [:pdf]
  end

case Application.fetch_env!(:mangalixir, :ecto_repos) do
  [Mangalixir.PostgresRepo] ->
    ExUnit.start(exclude: [:lite | exclude])
    Exq.Mock.start_link(mode: :inline)
    Ecto.Adapters.SQL.Sandbox.mode(Mangalixir.PostgresRepo, :manual)

  [Mangalixir.LiteRepo] ->
    ExUnit.start(exclude: [:normal | exclude], max_cases: 1)
    {:ok, _oban} = Mangalixir.Jobs.Oban.start_link()
    Ecto.Adapters.SQL.Sandbox.mode(Mangalixir.LiteRepo, :manual)
end
