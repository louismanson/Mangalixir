defmodule MangalixirWeb.Gettext do
  @moduledoc """
  The Gettext backend of the app, with the translations in `priv/gettext`.

  ## Examples

      use Gettext, backend: MangalixirWeb.Gettext

      gettext("Library")
      ngettext("1 tag", "%{count} tags", count)

  """
  use Gettext.Backend, otp_app: :mangalixir
end
