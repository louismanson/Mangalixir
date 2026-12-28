exclude =
  case Mangalixir.Library.Pdf.available?() do
    true -> []
    false -> [:pdf]
  end

ExUnit.start(exclude: exclude)
Exq.Mock.start_link(mode: :inline)

:mangalixir
|> Application.fetch_env!(:ecto_repos)
|> Enum.each(&Ecto.Adapters.SQL.Sandbox.mode(&1, :manual))
