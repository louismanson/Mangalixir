defmodule MangalixirWeb.LayoutsTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MangalixirWeb.Layouts

  describe "flash_group/1" do
    test "server messages dismiss themselves" do
      html =
        render_component(&Layouts.flash_group/1, flash: %{"info" => "Saved", "error" => "Failed"})
        |> LazyHTML.from_fragment()

      assert html |> LazyHTML.query("#flash-info[data-auto-dismiss]") |> Enum.count() == 1
      assert html |> LazyHTML.query("#flash-error[data-auto-dismiss]") |> Enum.count() == 1
    end

    test "connection errors stay until the connection comes back" do
      html = render_component(&Layouts.flash_group/1, flash: %{}) |> LazyHTML.from_fragment()

      assert html |> LazyHTML.query("#client-error") |> Enum.count() == 1
      assert html |> LazyHTML.query("#server-error") |> Enum.count() == 1
      assert html |> LazyHTML.query("[data-auto-dismiss]") |> Enum.count() == 0
    end
  end
end
