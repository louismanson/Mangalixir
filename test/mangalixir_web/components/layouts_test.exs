defmodule MangalixirWeb.LayoutsTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MangalixirWeb.Layouts

  describe "user_avatar/1" do
    test "points at the Gravatar of the normalized email" do
      src =
        render_component(&Layouts.user_avatar/1, email: "  Test@Example.COM ")
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("img")
        |> LazyHTML.attribute("src")

      assert src == [
               "https://www.gravatar.com/avatar/973dfe463ec85785f5f95af5ba3906eedb2d931c24e69824a89ea65dba4e813b?s=72&d=mp"
             ]
    end

    test "requests twice the rendered size" do
      src =
        render_component(&Layouts.user_avatar/1, email: "test@example.com", size: :lg)
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("img")
        |> LazyHTML.attribute("src")

      assert [url] = src
      assert url =~ "?s=192&"
    end

    test "keeps a placeholder behind the image" do
      html =
        render_component(&Layouts.user_avatar/1, email: "test@example.com")
        |> LazyHTML.from_fragment()

      assert html |> LazyHTML.query("span > .hero-user-solid + img[data-avatar]") |> Enum.count() ==
               1
    end
  end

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
