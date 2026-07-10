defmodule MangalixirWeb.UserSessionHTML do
  use MangalixirWeb, :html

  embed_templates "user_session_html/*"

  defp local_mail_adapter? do
    Application.get_env(:mangalixir, Mangalixir.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
