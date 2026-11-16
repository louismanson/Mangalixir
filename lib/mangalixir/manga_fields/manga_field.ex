defmodule Mangalixir.MangaFields.MangaField do
  use Ecto.Schema

  import Ecto.Changeset

  @kinds ~w(artist tag circle type language character)

  # Spaces and punctuation, ASCII, CJK and full width, that a name may carry
  # or leave out. Valid both as a Regex and as a PostgreSQL regular expression.
  @match_key_pattern String.trim(~S"""
                     [\s_!"#$%&'()*+,./:;<=>?@\[\\\]^`{|}~、。・「」『』【】〈〉《》！？：；，．～〜（）［］｛｝＆＋＝／＼｜＠＃＄％＊‘’“”…·•★☆♡♥-]
                     """)
  @timestamps_opts [type: :utc_datetime]

  schema "manga_fields" do
    field :kind, :string
    field :name, :string

    timestamps()
  end

  def kinds, do: @kinds

  def changeset(manga_field, attrs) do
    manga_field
    |> cast(attrs, [:kind, :name])
    |> update_change(:name, &normalize_name/1)
    |> validate_required([:kind, :name])
    |> validate_inclusion(:kind, @kinds)
    |> validate_length(:name, max: 120)
    |> unique_constraint([:kind, :name])
  end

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
  punctuation, so `Kanojo, Okarishimasu`, `kanojo_okarishimasu` and
  `Kanojo-Okarishimasu` are the same name.
  """
  def match_key(name) when is_binary(name) do
    name
    |> normalize_name()
    |> String.replace(Regex.compile!(@match_key_pattern, "u"), "")
  end

  def match_key(_name), do: ""

  @doc """
  The characters `match_key/1` drops, as a PostgreSQL regular expression.
  """
  def match_key_pattern, do: @match_key_pattern
end
