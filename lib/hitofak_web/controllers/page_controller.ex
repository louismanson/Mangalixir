defmodule HitoFakWeb.PageController do
  use HitoFakWeb, :controller

  alias HitoFak.Mangas

  def home(conn, _params) do
    mangas = Mangas.list_mangas()

    render(conn, :home, mangas: mangas)
  end

  def admin(conn, _params) do
    render(conn, :admin)
  end
end
