exclude =
  case Mangalixir.Library.Pdf.available?() do
    true -> []
    false -> [:pdf]
  end

ExUnit.start(exclude: exclude)
Exq.Mock.start_link(mode: :inline)
Ecto.Adapters.SQL.Sandbox.mode(Mangalixir.Repo, :manual)
