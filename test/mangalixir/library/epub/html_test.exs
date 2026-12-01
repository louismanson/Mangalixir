defmodule Mangalixir.Library.Epub.HtmlTest do
  use ExUnit.Case, async: true

  alias Mangalixir.Library.Epub.Html

  defp clean(body) do
    "<html><head><title/><script src='x.js'/></head><body>#{body}</body></html>"
    |> Html.parse()
    |> Html.sanitize(image_url: &"/img/#{&1}", link_url: fn href -> internal(href) end)
  end

  defp internal("#" <> id), do: "/read##{id}"
  defp internal(_href), do: nil

  test "keeps the text of a document whose empty tags would swallow it" do
    assert clean(~s(<p>One<a id="x"/> two</p><p/><div/>)) ==
             ~s(<p>One<span id="book-x"></span> two</p><p></p><div></div>)
  end

  test "keeps the formatting and puts the headings one level down" do
    assert clean(
             "<h1>One</h1><p><em>a</em> <strong>b</strong> <ruby>漢<rt>kan</rt></ruby><br/></p>"
           ) ==
             "<h2>One</h2><p><em>a</em> <strong>b</strong> <ruby>漢<rt>kan</rt></ruby><br/></p>"
  end

  test "drops scripts, styles, forms and embeds" do
    assert clean("""
           <script>alert(1)</script><style>p{}</style><iframe src="x">no</iframe>\
           <object data="x">no</object><form action="/admin"><input/>no</form>\
           <noscript><p>no</p></noscript><svg><script>alert(1)</script></svg><p>yes</p>\
           """) == "<p>yes</p>"
  end

  test "drops every attribute that is not on the list" do
    assert clean(
             ~s(<p class="a" style="position:fixed" onclick="alert(1\)" data-nav-close="" phx-click="x" dir="rtl" xml:lang="ja">a</p>)
           ) == ~s(<p lang="ja" dir="rtl">a</p>)

    assert clean(~s(<img src="a.jpg" alt="A" onerror="alert(1\)" srcset="http://evil"/>)) ==
             ~s(<img src="/img/a.jpg" alt="A" loading="lazy"/>)
  end

  test "only links to the book and to the web" do
    assert clean(~s(<a href="#n1">1</a>)) == ~s(<a href="/read#n1">1</a>)

    assert clean(~s(<a href="https://example.com/a">web</a>)) ==
             ~s(<a href="https://example.com/a" target="_blank" rel="noopener noreferrer nofollow">web</a>)

    for href <- [
          "javascript:alert(1)",
          "JAVASCRIPT:alert(1)",
          "java&#10;script:alert(1)",
          "data:text/html,x",
          "vbscript:x",
          "/admin"
        ] do
      assert clean(~s(<a href="#{href}">text</a>)) == "text"
    end
  end

  test "escapes the text and the attributes" do
    assert clean("<p>&lt;script&gt;alert(1)&lt;/script&gt; &amp; &nbsp;</p>") ==
             "<p>&lt;script&gt;alert(1)&lt;/script&gt; &amp;  </p>"

    assert clean(~s(<p id="&quot;&gt;&lt;img src=x&gt;">a</p>)) ==
             ~s(<p id="book-&quot;&gt;&lt;img-src=x&gt;">a</p>)
  end

  test "shows the image of an SVG cover" do
    assert clean(~s(<svg viewBox="0 0 1 1"><image xlink:href="cover.jpg"/></svg>)) ==
             ~s(<img src="/img/cover.jpg" alt="" loading="lazy"/>)
  end

  test "keeps the numbers of tables and lists only" do
    assert clean(~s(<ol start="3" type="a"><li value="9">a</li></ol>)) ==
             ~s(<ol start="3"><li value="9">a</li></ol>)

    assert clean(~s(<table><tbody><tr><td colspan="2" rowspan="x">a</td></tr></tbody></table>)) ==
             ~s(<table><tbody><tr><td colspan="2">a</td></tr></tbody></table>)
  end

  test "reads documents in other encodings" do
    latin1 = :unicode.characters_to_binary("<body><p>acción</p></body>", :utf8, :latin1)

    utf16 =
      <<0xFE, 0xFF>> <> :unicode.characters_to_binary("<p>acción</p>", :utf8, {:utf16, :big})

    assert latin1 |> Html.parse() |> Html.sanitize(image_url: & &1, link_url: & &1) ==
             "<p>acción</p>"

    assert utf16 |> Html.parse() |> Html.sanitize(image_url: & &1, link_url: & &1) ==
             "<p>acción</p>"
  end
end
