defmodule Mangalixir.MangaFields.MangaField do
  @moduledoc """
  A value of the catalog: an artist, tag, circle, type, language or character.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @kinds ~w(artist tag circle type language character)

  @match_key_pattern String.trim(~S"""
                     [\s_!"#$%&'()*+,./:;<=>?@\[\\\]^`{|}~、。・「」『』【】〈〉《》！？：；，．～〜（）［］｛｝＆＋＝／＼｜＠＃＄％＊‘’“”…·•★☆♡♥-]
                     """)
  @timestamps_opts [type: :utc_datetime]

  schema "manga_fields" do
    field :kind, :string
    field :name, :string

    timestamps()
  end

  @doc """
  The kinds of values in the catalog.

  ## Examples

      iex> kinds()
      ["artist", "tag", "circle", "type", "language", "character"]

  """
  def kinds, do: @kinds

  @doc """
  The changeset of a catalog value, with its name normalized.

  ## Examples

      iex> changeset(%MangaField{}, %{kind: "tag", name: "Big Glasses"}).changes.name
      "big_glasses"

      iex> changeset(%MangaField{}, %{kind: "genre", name: "Comedy"}).valid?
      false

  """
  def changeset(manga_field, attrs) do
    manga_field
    |> cast(attrs, [:kind, :name])
    |> update_change(:name, &normalize_name/1)
    |> validate_required([:kind, :name])
    |> validate_inclusion(:kind, @kinds)
    |> validate_length(:name, max: 120)
    |> unique_constraint([:kind, :name])
  end

  @doc """
  The form names are stored in: lowercase, with underscores for spaces.

  ## Examples

      iex> normalize_name(" Female : Big Glasses ")
      "female:big_glasses"

      iex> normalize_name(nil)
      nil

  """
  def normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/\s*:\s*/u, ":")
    |> String.replace(~r/\s+/u, "_")
  end

  def normalize_name(name), do: name

  @doc """
  The key two names are compared by: the normalized name without spaces or
  punctuation, ASCII, CJK or full width.

  ## Examples

      iex> match_key("Kanojo, Okarishimasu")
      "kanojookarishimasu"

      iex> match_key("kanojo_okarishimasu")
      "kanojookarishimasu"

      iex> match_key(nil)
      ""

  """
  def match_key(name) when is_binary(name) do
    name
    |> normalize_name()
    |> String.replace(Regex.compile!(@match_key_pattern, "u"), "")
  end

  def match_key(_name), do: ""

  @doc """
  The characters `match_key/1` drops, as a regular expression PostgreSQL
  reads too.

  ## Examples

      iex> "a-b" =~ Regex.compile!(match_key_pattern(), "u")
      true

  """
  def match_key_pattern, do: @match_key_pattern
end
