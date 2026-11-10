# Mangalixir

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## Library folder

The manga pages and the series covers live in the library folder, which keeps them out of the app and its container. It holds `mangas/` and `series/`, and the app serves it at `/uploads`.

* **With Docker**, the docker-compose sets the folder: mount a folder from the host as a volume and point `LIBRARY_PATH` at it. The settings then show the folder but can't change it.

  ```yaml
  services:
    app:
      environment:
        LIBRARY_PATH: /library
      volumes:
        - ${MANGAS_DIR:-./mangas}:/library
  ```

* **Without `LIBRARY_PATH`**, an admin types the absolute path of a folder on the server in Settings → Storage. Saving another folder moves `mangas/` and `series/` there, and a folder that already has them is refused. In development the folder starts at `priv/static/uploads`.
