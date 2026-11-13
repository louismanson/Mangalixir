defmodule Mangalixir.Release do
  @moduledoc """
  Database tasks for the release, which runs without Mix. The image's
  `bin/start` runs `migrate` and `seed` before it starts the app.
  """
  @app :mangalixir

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  @doc """
  Seeds a new install: the default manga fields and the admin from
  `MANGALIXIR_ADMIN_EMAIL` and `MANGALIXIR_ADMIN_PASSWORD`. A database that
  already has users is left as it is, so restarting the container changes
  nothing.
  """
  def seed do
    load_app()

    for repo <- repos() do
      {:ok, _, _} =
        Ecto.Migrator.with_repo(repo, fn _repo -> Mangalixir.Seeds.seed_new_install!() end)
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos, do: Application.fetch_env!(@app, :ecto_repos)

  defp load_app do
    Application.ensure_all_started(:ssl)
    Application.ensure_loaded(@app)
  end
end
