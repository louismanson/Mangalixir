defmodule Mangalixir.Library.Epub.Xml do
  @moduledoc """
  Reads the XML files of an EPUB into a small tree of elements.

  Names lose their namespace prefix (`dc:title` reads `title`) and stay
  strings. Documents that declare entities are refused and external DTDs are
  never loaded, so a book can't read other files or grow without end.
  """

  @options [:skip_external_dtd, :disallow_entities, external_entities: :none]

  defstruct name: "", attrs: %{}, children: []

  @type t :: %__MODULE__{
          name: String.t(),
          attrs: %{String.t() => String.t()},
          children: [t() | String.t()]
        }

  @doc """
  The root element of an XML document.

  ## Examples

      iex> parse(~s(<dc:title xmlns:dc="d" id="t">Naruto</dc:title>))
      {:ok, %Xml{name: "title", attrs: %{"id" => "t"}, children: ["Naruto"]}}

      iex> parse("not xml")
      :error

  """
  def parse(xml) when is_binary(xml) do
    xml
    |> :xmerl_sax_parser.stream([event_fun: &event/3, event_state: [[]]] ++ @options)
    |> root()
  end

  defp root({:ok, [[%__MODULE__{} = root]], _rest}), do: {:ok, root}
  defp root(_error), do: :error

  defp event({:startElement, _uri, name, _qualified, attrs}, _location, stack),
    do: [[], {to_string(name), Map.new(attrs, &attr/1)} | stack]

  defp event({:endElement, _uri, _name, _qualified}, _location, [
         children,
         {name, attrs},
         siblings | stack
       ]) do
    element = %__MODULE__{name: name, attrs: attrs, children: Enum.reverse(children)}

    [[element | siblings] | stack]
  end

  defp event({:characters, text}, _location, [children | stack]),
    do: [[to_string(text) | children] | stack]

  defp event(_event, _location, stack), do: stack

  defp attr({_uri, _prefix, name, value}), do: {to_string(name), to_string(value)}

  @doc """
  Every element called `name` inside `element`, at any depth, in order.

  ## Examples

      iex> all(package, "item")
      [%Xml{name: "item"}, %Xml{name: "item"}]

  """
  def all(%__MODULE__{children: children}, name), do: Enum.flat_map(children, &matches(&1, name))

  defp matches(%__MODULE__{name: name} = element, name), do: [element | all(element, name)]
  defp matches(%__MODULE__{} = element, name), do: all(element, name)
  defp matches(_text, _name), do: []

  @doc """
  The first element called `name` inside `element`, or nil.

  ## Examples

      iex> first(package, "spine")
      %Xml{name: "spine"}

      iex> first(package, "missing")
      nil

  """
  def first(%__MODULE__{} = element, name), do: element |> all(name) |> List.first()

  @doc """
  The elements called `name` directly inside `element`.

  ## Examples

      iex> children(nav_map, "navPoint")
      [%Xml{name: "navPoint"}]

  """
  def children(%__MODULE__{children: children}, name),
    do: Enum.filter(children, &match?(%__MODULE__{name: ^name}, &1))

  @doc """
  The text of an element, with its whitespace collapsed. Nil has none.

  ## Examples

      iex> text(%Xml{name: "title", children: ["One ", "Piece"]})
      "One Piece"

      iex> text(nil)
      ""

  """
  def text(nil), do: ""

  def text(%__MODULE__{} = element) do
    element
    |> raw_text()
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
  end

  defp raw_text(%__MODULE__{children: children}), do: Enum.map_join(children, &raw_text/1)
  defp raw_text(text) when is_binary(text), do: text
end
