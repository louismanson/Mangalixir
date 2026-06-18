defmodule HitoFakWeb.PageController do
  use HitoFakWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
