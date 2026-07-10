defmodule HitoFakWeb.UserSessionHTML do
  use HitoFakWeb, :html

  embed_templates "user_session_html/*"

  defp local_mail_adapter? do
    Application.get_env(:hitofak, HitoFak.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
