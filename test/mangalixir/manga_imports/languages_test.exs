defmodule Mangalixir.MangaImports.LanguagesTest do
  use ExUnit.Case, async: true

  alias Mangalixir.MangaImports.Languages

  test "names the languages by their code" do
    assert Languages.names("en") == ["english"]
    assert Languages.names("EN-us") == ["english"]
    assert Languages.names("pt_BR") == ["brazilian portuguese"]
    assert Languages.names("eo") == ["eo"]
    assert Languages.names("und") == []
    assert Languages.names("") == []
  end
end
