defmodule Mangalixir.Mailer do
  @moduledoc """
  Sends the emails of the app with Swoosh.
  """

  use Swoosh.Mailer, otp_app: :mangalixir
end
