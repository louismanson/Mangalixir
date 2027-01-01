exclude =
  case Mangalixir.Library.Pdf.available?() do
    true -> []
    false -> [:pdf]
  end

[repo] = Application.fetch_env!(:mangalixir, :ecto_repos)

case repo do
  Mangalixir.PostgresRepo ->
    ExUnit.start(exclude: [:lite | exclude])
    Exq.Mock.start_link(mode: :inline)

  Mangalixir.LiteRepo ->
    ExUnit.start(exclude: [:normal | exclude], max_cases: 1)
    {:ok, _oban} = Mangalixir.Jobs.Oban.start_link()
end

Ecto.Adapters.SQL.Sandbox.mode(repo, :manual)
