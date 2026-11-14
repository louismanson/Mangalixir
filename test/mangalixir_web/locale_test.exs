defmodule MangalixirWeb.LocaleTest do
  use MangalixirWeb.ConnCase, async: true

  import Mangalixir.AccountsFixtures

  alias Mangalixir.Accounts.UserNotifier
  alias MangalixirWeb.Locale

  @cookie "_mangalixir_locale"

  defp page_lang(conn) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query("html")
    |> LazyHTML.attribute("lang")
  end

  defp select(conn, selector) do
    conn
    |> html_response(200)
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
  end

  test "every supported locale has a catalog" do
    assert Enum.sort(Enum.map(Locale.locales(), &elem(&1, 0))) ==
             Enum.sort(Gettext.known_locales(MangalixirWeb.Gettext))
  end

  describe "choosing the language" do
    test "defaults to English without remembering anything", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert page_lang(conn) == ["en"]
      refute Map.has_key?(conn.resp_cookies, @cookie)
    end

    test "renders the page in the requested language", %{conn: conn} do
      conn = get(conn, ~p"/series?locale=es")

      assert page_lang(conn) == ["es"]

      assert conn |> select("#global-search-input") |> LazyHTML.attribute("placeholder") ==
               ["Buscar títulos, artistas, etiquetas…"]
    end

    test "translates Korean plurals and interpolations", %{conn: conn} do
      conn = get(conn, ~p"/?locale=ko")

      assert page_lang(conn) == ["ko"]

      Gettext.with_locale(MangalixirWeb.Gettext, "ko", fn ->
        assert Gettext.ngettext(MangalixirWeb.Gettext, "1 manga", "%{count} mangas", 3) ==
                 "만화 3편"
      end)
    end

    test "translates Japanese plurals and interpolations", %{conn: conn} do
      conn = get(conn, ~p"/?locale=ja")

      assert page_lang(conn) == ["ja"]

      Gettext.with_locale(MangalixirWeb.Gettext, "ja", fn ->
        assert Gettext.ngettext(MangalixirWeb.Gettext, "1 manga", "%{count} mangas", 3) ==
                 "3冊のマンガ"
      end)
    end

    test "translates Chinese plurals and interpolations", %{conn: conn} do
      conn = get(conn, ~p"/?locale=zh")

      assert page_lang(conn) == ["zh"]

      Gettext.with_locale(MangalixirWeb.Gettext, "zh", fn ->
        assert Gettext.ngettext(MangalixirWeb.Gettext, "1 manga", "%{count} mangas", 3) ==
                 "3 部漫画"
      end)
    end

    test "translates Brazilian Portuguese plurals and interpolations", %{conn: conn} do
      conn = get(conn, ~p"/?locale=pt_BR")

      assert page_lang(conn) == ["pt-BR"]

      Gettext.with_locale(MangalixirWeb.Gettext, "pt_BR", fn ->
        assert Gettext.ngettext(MangalixirWeb.Gettext, "1 manga", "%{count} mangas", 0) ==
                 "0 mangá"

        assert Gettext.ngettext(MangalixirWeb.Gettext, "1 manga", "%{count} mangas", 3) ==
                 "3 mangás"
      end)
    end

    test "keeps the language on the next pages", %{conn: conn} do
      conn = conn |> get(~p"/?locale=ko") |> get(~p"/series")

      assert page_lang(conn) == ["ko"]
    end

    test "lets a new parameter replace the remembered language", %{conn: conn} do
      conn = conn |> get(~p"/?locale=ko") |> get(~p"/?locale=es") |> get(~p"/series")

      assert page_lang(conn) == ["es"]
    end

    test "ignores unsupported parameters", %{conn: conn} do
      for query <- ["locale=fr", "locale[]=es", "locale[es]=1"] do
        conn = get(conn, "/?" <> query)

        assert page_lang(conn) == ["en"]
        refute Map.has_key?(conn.resp_cookies, @cookie)
      end
    end

    test "ignores a tampered cookie", %{conn: conn} do
      conn = conn |> put_req_cookie(@cookie, "../../evil") |> get(~p"/")

      assert page_lang(conn) == ["en"]
    end

    test "keeps the language after logging in and out", %{conn: conn} do
      user = user_fixture() |> set_password()

      conn =
        conn
        |> get(~p"/?locale=es")
        |> post(~p"/users/log-in", %{
          "user" => %{"email" => user.email, "password" => valid_user_password()}
        })
        |> get(~p"/")

      assert page_lang(conn) == ["es"]

      conn = conn |> delete(~p"/users/log-out") |> get(~p"/")

      assert page_lang(conn) == ["es"]
    end
  end

  describe "site footer" do
    test "lets visitors change the language and log in", %{conn: conn} do
      conn = get(conn, ~p"/series?#{[q: "a b"]}")

      for code <- ~w(en es ko) do
        assert conn |> select("#footer-locale-#{code}") |> LazyHTML.attribute("href") ==
                 ["/series?locale=#{code}&q=a+b"]
      end

      assert conn |> select("#footer-log-in-link") |> LazyHTML.attribute("href") ==
               [~p"/users/log-in"]
    end

    test "starts collapsed, showing only the current language", %{conn: conn} do
      conn = get(conn, ~p"/?locale=ko")

      assert conn |> select("#footer-locales[open]") |> Enum.count() == 0

      assert conn |> select("#footer-locale-toggle [lang]") |> LazyHTML.attribute("lang") == [
               "ko"
             ]

      assert conn |> select("#footer-locales [aria-current]") |> LazyHTML.attribute("lang") == [
               "ko"
             ]
    end

    test "drops the log in link for logged in users", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/")

      assert conn |> select("#footer-log-in-link") |> Enum.count() == 0
      assert conn |> select("#footer-locales") |> Enum.count() == 1
    end
  end

  describe "account menu selector" do
    test "stays hidden for visitors", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert conn |> select("#user-menu-locales") |> Enum.count() == 0
    end

    test "offers every language in the account menu", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/")

      for code <- ~w(en es ko) do
        assert conn |> select("#user-menu-locale-#{code}") |> LazyHTML.attribute("href") ==
                 ["/?locale=#{code}"]
      end
    end

    test "marks the current language", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/?locale=ko")

      assert conn |> select("#user-menu-locales [aria-current]") |> LazyHTML.attribute("lang") ==
               ["ko"]
    end

    test "starts collapsed, showing only the current language", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/?locale=ko")

      assert conn |> select("#user-menu-locales[open]") |> Enum.count() == 0

      assert conn |> select("#user-menu-locale-toggle [lang]") |> LazyHTML.attribute("lang") == [
               "ko"
             ]
    end

    test "keeps the page and its query", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/series?#{[q: "a b", locale: "ko"]}")

      assert conn |> select("#user-menu-locale-es") |> LazyHTML.attribute("href") ==
               ["/series?locale=es&q=a+b"]
    end

    test "links home from a request that cannot be repeated" do
      conn = build_conn(:post, "/admin/mangas") |> fetch_query_params() |> Locale.call([])

      assert Enum.map(conn.assigns.locale_options, & &1.path) ==
               [
                 "/?locale=en",
                 "/?locale=es",
                 "/?locale=pt_BR",
                 "/?locale=ko",
                 "/?locale=ja",
                 "/?locale=zh"
               ]
    end
  end

  describe "account emails" do
    test "use the language of the current request" do
      user = user_fixture()

      Gettext.with_locale(MangalixirWeb.Gettext, "es", fn ->
        assert {:ok, email} = UserNotifier.deliver_update_email_instructions(user, "http://url")

        assert email.subject == "Instrucciones para cambiar el correo"
        assert email.text_body =~ "http://url"
      end)
    end
  end

  describe "validation errors" do
    test "use the chosen language", %{conn: conn} do
      conn =
        conn
        |> get(~p"/?locale=es")
        |> post(~p"/users/register", %{"user" => %{"email" => "with spaces"}})

      assert conn |> select("#registration-form") |> LazyHTML.text() =~
               "debe incluir @ y no tener espacios"
    end
  end
end
