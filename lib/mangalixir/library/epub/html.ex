defmodule Mangalixir.Library.Epub.Html do
  @moduledoc """
  Turns the documents of an EPUB into HTML that is safe to show inside the
  app. A book is an untrusted file, so only the elements and attributes of a
  short list stay: no scripts, no styles, no forms, and no URL that the app
  didn't build, except plain web links.

  The documents are XHTML and the parser reads HTML, where `<title/>` opens a
  title that swallows the rest of the document. So the empty elements are
  spelled out as `<title></title>` first.
  """

  @empty_tag ~r{<([A-Za-z][\w:.-]*+)((?:[^<>"']++|"[^"<]*+"|'[^'<]*+')*+)>}
  @web_link ~r{\A(?:https?://|mailto:)[^\s\x00-\x1f]+\z}iu

  @kept_tags ~w(
    p div span br hr blockquote pre code
    em i strong b u s small sub sup cite q dfn abbr mark del ins
    ul ol li dl dt dd
    table caption thead tbody tfoot tr th td
    ruby rb rt rp rtc
    figure figcaption section article aside header footer
  )

  @headings %{
    "h1" => "h2",
    "h2" => "h3",
    "h3" => "h4",
    "h4" => "h5",
    "h5" => "h6",
    "h6" => "h6"
  }

  @dropped_tags ~w(
    head title script style noscript template iframe frame frameset object embed applet
    form input button select textarea option audio video source track canvas map area
    link meta base
  )

  @id_prefix "book-"

  @doc """
  The tree of a document, as `LazyHTML.to_tree/1` returns it.

  ## Examples

      iex> parse("<html><head><title/></head><body><p>Hi</p></body></html>")
      [{"html", [], [{"head", [], [{"title", [], []}]}, {"body", [], [{"p", [], ["Hi"]}]}]}]

  """
  def parse(xhtml) when is_binary(xhtml) do
    xhtml
    |> to_utf8()
    |> then(&Regex.replace(@empty_tag, &1, fn tag, name, attrs -> open_tag(tag, name, attrs) end))
    |> LazyHTML.from_document()
    |> LazyHTML.to_tree()
  end

  defp open_tag(tag, name, attrs) do
    attrs
    |> String.ends_with?("/")
    |> expanded_tag(tag, name, attrs)
  end

  defp expanded_tag(false = _empty?, tag, _name, _attrs), do: tag

  defp expanded_tag(true = _empty?, tag, name, _attrs)
       when name in ~w(br hr img col wbr input link meta area base embed param source track),
       do: tag

  defp expanded_tag(true = _empty?, _tag, name, attrs),
    do: "<#{name}#{String.trim_trailing(attrs, "/")}></#{name}>"

  defp to_utf8(binary) do
    binary
    |> :unicode.bom_to_encoding()
    |> decode(binary)
  end

  defp decode({:latin1, 0}, binary), do: utf8_or_latin1(String.valid?(binary), binary)

  defp decode({encoding, bom_size}, binary) do
    binary
    |> binary_part(bom_size, byte_size(binary) - bom_size)
    |> :unicode.characters_to_binary(encoding)
    |> converted()
  end

  defp utf8_or_latin1(true = _valid?, binary), do: binary

  defp utf8_or_latin1(false = _valid?, binary),
    do: :unicode.characters_to_binary(binary, :latin1)

  defp converted(binary) when is_binary(binary), do: binary
  defp converted({_error, converted, _rest}), do: converted

  @doc """
  The images a document shows, as written in it.

  ## Examples

      iex> images(parse(~s(<body><img src="a.jpg"/><svg><image xlink:href="b.jpg"/></svg></body>)))
      ["a.jpg", "b.jpg"]

  """
  def images(tree) when is_list(tree), do: Enum.flat_map(tree, &node_images/1)

  defp node_images({tag, attrs, children}) when tag in ["img", "image"],
    do: List.wrap(image_source(attrs)) ++ images(children)

  defp node_images({_tag, _attrs, children}), do: images(children)
  defp node_images(_text_or_comment), do: []

  defp image_source(attrs), do: Enum.find_value(["src", "xlink:href", "href"], &attr(attrs, &1))

  @doc """
  The links of the first `nav` whose `epub:type` is `toc`, else of the first
  one, as `%{href: href, title: title, depth: depth}`, in order. The depth of
  a link is how many lists it is inside of, from 0.

  ## Examples

      iex> nav_links(parse(~s(<nav epub:type="toc"><ol><li><a href="1.xhtml">One</a></li></ol></nav>)))
      [%{href: "1.xhtml", title: "One", depth: 0}]

  """
  def nav_links(tree) do
    navs = elements(tree, "nav")

    navs
    |> Enum.find(List.first(navs), fn {_tag, attrs, _children} ->
      "toc" in String.split(attr(attrs, "epub:type") || "")
    end)
    |> links_of_nav()
  end

  defp links_of_nav(nil), do: []
  defp links_of_nav({_tag, _attrs, children}), do: links(children, -1)

  defp links(nodes, depth), do: Enum.flat_map(nodes, &node_links(&1, depth))

  defp node_links({"a", attrs, children}, depth) do
    attrs
    |> attr("href")
    |> nav_link(text(children), max(depth, 0))
  end

  defp node_links({tag, _attrs, children}, depth) when tag in ["ol", "ul"],
    do: links(children, depth + 1)

  defp node_links({_tag, _attrs, children}, depth), do: links(children, depth)
  defp node_links(_text_or_comment, _depth), do: []

  defp nav_link(nil, _title, _depth), do: []
  defp nav_link(_href, "", _depth), do: []
  defp nav_link(href, title, depth), do: [%{href: href, title: title, depth: depth}]

  defp elements(nodes, tag), do: Enum.flat_map(nodes, &node_elements(&1, tag))

  defp node_elements({tag, _attrs, children} = node, tag), do: [node | elements(children, tag)]
  defp node_elements({_tag, _attrs, children}, tag), do: elements(children, tag)
  defp node_elements(_text_or_comment, _tag), do: []

  defp text(nodes) do
    nodes
    |> Enum.map_join(&node_text/1)
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
  end

  defp node_text({_tag, _attrs, children}), do: Enum.map_join(children, &node_text/1)
  defp node_text({:comment, _text}), do: ""
  defp node_text(text) when is_binary(text), do: text

  @doc """
  The body of a document as safe HTML.

  `:image_url` gets the source of an image and returns the URL to show it
  from, and `:link_url` gets the target of a link of the book and returns the
  URL of the reader. Both return nil to leave the image or the link out; the
  text of a link always stays.

  The headings go down one level, since the page has its own title, and the
  ids get a prefix so they can't clash with the ones of the app.

  ## Examples

      iex> sanitize(parse("<h1>One</h1><script>alert(1)</script>"), image_url: &url/1, link_url: &url/1)
      "<h2>One</h2>"

  """
  def sanitize(tree, opts) do
    opts = Map.new(opts)

    tree
    |> elements("body")
    |> Enum.flat_map(fn {_tag, _attrs, children} -> clean(children, opts) end)
    |> LazyHTML.Tree.to_html()
  end

  @doc """
  The id an element of the book has after `sanitize/2`.

  ## Examples

      iex> book_id("note1")
      "book-note1"

  """
  def book_id(id), do: @id_prefix <> String.replace(id, ~r/\s+/u, "-")

  defp clean(nodes, opts), do: Enum.flat_map(nodes, &clean_node(&1, opts))

  defp clean_node(text, _opts) when is_binary(text), do: [text]
  defp clean_node({:comment, _text}, _opts), do: []
  defp clean_node({tag, _attrs, _children}, _opts) when tag in @dropped_tags, do: []

  defp clean_node({"svg", _attrs, children}, opts) do
    children
    |> images()
    |> Enum.flat_map(&image(&1, "", opts))
  end

  defp clean_node({tag, attrs, _children}, opts) when tag in ["img", "image"] do
    attrs
    |> image_source()
    |> image(attr(attrs, "alt") || "", opts)
  end

  defp clean_node({"a", attrs, children}, opts) do
    attrs
    |> attr("href")
    |> link_attrs(opts)
    |> link(common_attrs(attrs), clean(children, opts))
  end

  defp clean_node({tag, attrs, children}, opts) when is_map_key(@headings, tag),
    do: [{Map.fetch!(@headings, tag), common_attrs(attrs), clean(children, opts)}]

  defp clean_node({tag, attrs, children}, opts) when tag in @kept_tags,
    do: [{tag, common_attrs(attrs) ++ tag_attrs(tag, attrs), clean(children, opts)}]

  defp clean_node({_tag, _attrs, children}, opts), do: clean(children, opts)

  defp image(nil, _alt, _opts), do: []

  defp image(source, alt, opts) do
    source
    |> opts.image_url.()
    |> image_node(alt)
  end

  defp image_node(nil, _alt), do: []
  defp image_node(url, alt), do: [{"img", [{"src", url}, {"alt", alt}, {"loading", "lazy"}], []}]

  defp link_attrs(nil, _opts), do: []

  defp link_attrs(href, opts) do
    href = String.trim(href)

    @web_link
    |> Regex.match?(href)
    |> link_attrs(href, opts)
  end

  defp link_attrs(true = _web_link?, href, _opts),
    do: [{"href", href}, {"target", "_blank"}, {"rel", "noopener noreferrer nofollow"}]

  defp link_attrs(false = _web_link?, href, opts) do
    href
    |> opts.link_url.()
    |> href_attr()
  end

  defp href_attr(nil), do: []
  defp href_attr(url), do: [{"href", url}]

  defp link([], [], children), do: children
  defp link([], common, children), do: [{"span", common, children}]
  defp link(link_attrs, common, children), do: [{"a", common ++ link_attrs, children}]

  defp common_attrs(attrs) do
    id_attr(attr(attrs, "id") || attr(attrs, "name")) ++
      lang_attr(attr(attrs, "lang") || attr(attrs, "xml:lang")) ++ dir_attr(attr(attrs, "dir"))
  end

  defp id_attr(nil), do: []
  defp id_attr(id), do: [{"id", book_id(id)}]

  defp lang_attr(nil), do: []
  defp lang_attr(lang), do: [{"lang", lang}]

  defp dir_attr(dir) when dir in ["ltr", "rtl"], do: [{"dir", dir}]
  defp dir_attr(_dir), do: []

  defp tag_attrs(tag, attrs) when tag in ["td", "th"],
    do: number_attr(attrs, "colspan") ++ number_attr(attrs, "rowspan")

  defp tag_attrs("ol", attrs), do: number_attr(attrs, "start")
  defp tag_attrs("li", attrs), do: number_attr(attrs, "value")
  defp tag_attrs(_tag, _attrs), do: []

  defp number_attr(attrs, name) do
    attrs
    |> attr(name)
    |> number_value(name)
  end

  defp number_value(nil, _name), do: []

  defp number_value(value, name) do
    case Integer.parse(value) do
      {number, ""} when number in 1..1000 -> [{name, to_string(number)}]
      _not_a_number -> []
    end
  end

  defp attr(attrs, name) do
    case List.keyfind(attrs, name, 0) do
      {_name, value} when value != "" -> value
      _missing_or_blank -> nil
    end
  end
end
