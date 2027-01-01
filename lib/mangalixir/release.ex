defmodule Mangalixir.Release do
  @moduledoc """
  Database tasks for the release, which runs without Mix. The image's
  `bin/start` runs `migrate` and `seed` before it starts the app.
  """
  @app :mangalixir

  @doc """
  Runs the pending migrations of every repo. The lite edition gets its database
  file first.

  ## Examples

      $ bin/mangalixir eval "Mangalixir.Release.migrate()"

  """
  def migrate do
    load_app()

    for repo <- repos() do
      create_database(repo)
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  defp create_database(Mangalixir.LiteRepo = repo),
    do: repo.__adapter__().storage_up(repo.config())

  defp create_database(_repo), do: :ok

  @doc """
  Seeds a new install: the default manga fields and the admin from
  `MANGALIXIR_ADMIN_EMAIL` and `MANGALIXIR_ADMIN_PASSWORD`. A database that
  already has users is left as it is, so restarting the container changes
  nothing.

  ## Examples

      $ bin/mangalixir eval "Mangalixir.Release.seed()"

  """
  def seed do
    load_app()

    for repo <- repos() do
      {:ok, _, _} =
        Ecto.Migrator.with_repo(repo, fn _repo -> Mangalixir.Seeds.seed_new_install!() end)
    end
  end

  @doc """
  Moves the uploads still in the old layout of the library, see
  `Mangalixir.LibraryLayout`. The image's `bin/start` runs it after `migrate`.

  ## Examples

      $ bin/mangalixir eval "Mangalixir.Release.migrate_library()"

  """
  def migrate_library do
    load_app()

    for repo <- repos() do
      {:ok, moved, _} =
        Ecto.Migrator.with_repo(repo, fn _repo -> Mangalixir.LibraryLayout.migrate() end)

      IO.puts("Library layout: moved #{moved.mangas} mangas and #{moved.covers} series covers")
    end
  end

  @doc """
  Rolls `repo` back to `version`.

  ## Examples

      $ bin/mangalixir eval "Mangalixir.Release.rollback(Mangalixir.PostgresRepo, 20261020110508)"

  """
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
