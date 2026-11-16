defmodule Mangalixir.Accounts.UserNotifier do
  @moduledoc """
  Delivers account-related emails, written in the locale of the current process.
  """

  use Gettext, backend: MangalixirWeb.Gettext

  import Swoosh.Email

  alias Mangalixir.Accounts.User
  alias Mangalixir.Mailer

  defp deliver(recipient, subject, body) do
    email =
      new()
      |> to(recipient)
      |> from({"Mangalixir", "contact@example.com"})
      |> subject(subject)
      |> text_body(body)

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    end
  end

  defp instructions_body(user, url, instructions, ignore_notice) do
    """

    ==============================

    #{gettext("Hi %{email},", email: user.email)}

    #{instructions}

    #{url}

    #{ignore_notice}

    ==============================
    """
  end

  @doc """
  Delivers the instructions to update a user email.

  ## Examples

      iex> deliver_update_email_instructions(user, "https://example.com/confirm")
      {:ok, %Swoosh.Email{}}

  """
  def deliver_update_email_instructions(user, url) do
    deliver(
      user.email,
      gettext("Update email instructions"),
      instructions_body(
        user,
        url,
        gettext("You can change your email by visiting the URL below:"),
        gettext("If you didn't request this change, please ignore this.")
      )
    )
  end

  @doc """
  Delivers the instructions to log in with a magic link, or to confirm the
  account when the user never did.

  ## Examples

      iex> deliver_login_instructions(user, "https://example.com/log-in")
      {:ok, %Swoosh.Email{}}

  """
  def deliver_login_instructions(user, url) do
    case user do
      %User{confirmed_at: nil} -> deliver_confirmation_instructions(user, url)
      _ -> deliver_magic_link_instructions(user, url)
    end
  end

  defp deliver_magic_link_instructions(user, url) do
    deliver(
      user.email,
      gettext("Log in instructions"),
      instructions_body(
        user,
        url,
        gettext("You can log into your account by visiting the URL below:"),
        gettext("If you didn't request this email, please ignore this.")
      )
    )
  end

  defp deliver_confirmation_instructions(user, url) do
    deliver(
      user.email,
      gettext("Confirmation instructions"),
      instructions_body(
        user,
        url,
        gettext("You can confirm your account by visiting the URL below:"),
        gettext("If you didn't create an account with us, please ignore this.")
      )
    )
  end
end
