# Mangalixir

Mangalixir is a self-hosted manga library and reader. You upload folders of
pages from the browser, it files them by artist, tag, series and language, and
you read them from any device on your network. It is a Phoenix app backed by
Postgres, and it ships as a Docker image that runs on a NAS. A
[lite edition](#lite-edition) runs in a single container, with SQLite.

The defaults suit a home server: one admin, plain HTTP on the local network,
and files stored in a normal folder you can back up or browse from another
computer.

## What it does

* Imports a whole folder of mangas at once. Each subfolder becomes a manga, and
  its metadata comes from the folder name and an optional `info.txt`.
* Takes light novels as EPUB files, on their own or inside an imported folder,
  and reads them as text.
* Scans the library folder for manga folders and CBZ, ZIP, PDF and EPUB
  files, and reads them where they are.
* Browses the library by artist, circle, type, language, character, tag and
  series, with a search box in the navbar.
* Groups official chapters under an original series (say, Naruto) and links
  the parodies and doujinshi that reference that series by name.
* Reads right-to-left or left-to-right, one page or two at a time. The arrow
  keys turn pages, and the home page remembers the last 20 mangas you opened
  on that browser.
* Hides mangas that carry a blacklisted tag, and can show an age confirmation
  before adult content.
* Comes in English, Spanish and Korean, with light and dark themes.

Only admins can upload, edit or change settings. Everything under `/admin`
requires an admin account.

## Install with Docker (a NAS or any computer)

The `louismanson/mangalixir` image is on Docker Hub for `linux/amd64` and
`linux/arm64`, so it runs on NAS boxes (UGREEN, Synology, QNAP, TrueNAS), mini
PCs, Raspberry Pi and any computer with Docker. All you need is
[`docker-compose.yml`](docker-compose.yml), which runs the app, its Postgres
database and the Redis that queues its background jobs:

1. Copy `docker-compose.yml` to a folder on the server, such as
   `/volume1/docker/mangalixir` on a NAS.
2. Edit it:
   * `MANGALIXIR_ADMIN_EMAIL` and `MANGALIXIR_ADMIN_PASSWORD`: the admin account.
   * `PUID` and `PGID`: the user and group that own the manga folder on the
     server. Run `id` over SSH to see yours (on Synology it is often `1026`/`100`).
   * `./mangas` in `volumes`: the folder for the manga library. Point it at a
     shared folder if you want to reach the files from other computers.
   * The database password, in `DATABASE_URL` and `POSTGRES_PASSWORD`, if you like.
3. Start it: in the NAS Docker app, create a project from that folder, or run
   `docker compose up -d` in it.
4. Open `http://<server-ip>:4000` and log in with the admin account.

The first start creates the tables, the default tags and the admin from the
compose file. Later starts only apply the migrations of a new version and leave
the data as it is: the admin keeps the password set in the app, and the tags
you deleted stay deleted. If you forget the password, ask for a login link on
the log-in page and read it in the logs.

Everything stays in the folders next to `docker-compose.yml`, so it survives
updates:

| Folder      | Holds                                                         |
| ----------- | ------------------------------------------------------------- |
| `mangas/`   | The library: `series/`, `mangas/` and `ebooks/` (see below)   |
| `postgres/` | The database                                                  |
| `redis/`    | The queue of the background jobs                              |
| `data/`     | The secret key generated on the first start                   |

To update:

```bash
docker compose pull && docker compose up -d
```

### Lite edition

For a NAS with little memory, use
[`docker-compose.lite.yml`](docker-compose.lite.yml) instead. It is the same
image with `MANGALIXIR_EDITION: lite`: one container, without Postgres or
Redis, which keeps its database and its background jobs in a SQLite file.

```bash
docker compose -f docker-compose.lite.yml up -d
```

* The two editions don't share data. Pick one before you import your library.
* It has no Admin → Background jobs page. Admin → Library scan still shows the
  scans.
* The search ignores the case of plain letters only: `pokémon` doesn't find
  `POKÉMON`.
* The first import of a big library takes longer, as SQLite saves one change
  at a time.
* `data/` holds the database, `mangalixir.db`. Keep it on a disk of the NAS,
  not on a network share, and stop the container before you copy it as a
  backup.
* To let the disks sleep, set Settings → Library scan to a longer interval,
  such as 24 hours.

### Options

| Variable          | Default | What it does |
| ----------------- | ------- | ------------ |
| `MANGALIXIR_EDITION` | `normal` | `lite` runs without Postgres and Redis, see [Lite edition](#lite-edition). |
| `DATABASE_PATH`   | `mangalixir.db` in `data/` | The SQLite file of the lite edition. |
| `PORT`            | `4000`  | The port inside the container. To change the port on the server, change the left side of `ports` instead. |
| `PHX_HOST`        | unset   | The domain, when the app is behind a reverse proxy with HTTPS (`mangas.example.com`). Without it, the app answers on any address of the server. |
| `PHX_SCHEME`      | `https` with `PHX_HOST`, else `http` | The scheme of the links the app builds. |
| `PUID` / `PGID`   | `1000`  | The user the app runs as, which owns the files it writes to the library. |
| `REDIS_URL`       | `redis://127.0.0.1:6379` | The Redis of the background jobs (`redis://:password@host:6379`). |
| `SECRET_KEY_BASE` | generated in `data/` | Signs the sessions. Set it to manage it yourself. |

There is no mail service. The login links and email-change links the app would
email are written to the logs instead:

```bash
docker compose logs app
```

## Importing mangas

Admin → Import mangas takes one parent folder and creates a manga for every folder
inside it. Admin → New manga does the same for a single folder. In both cases
the app keeps the image files (JPG, PNG, GIF, WebP, AVIF), sorts them by
filename and stores them as `0001.jpg`, `0002.jpg` and so on.

The folder name fills in what it can:

| Folder name                  | Read as                            |
| ---------------------------- | ---------------------------------- |
| `[Artist] Title (12345)`     | Artist, title and id               |
| `[Artist] Title`             | Artist and title                   |
| `Chapter 5`, `Capítulo 5`, `Ch. 5`, `c005`, `#5`, `Ep 5`, `第5話`, `Vol 5`, `5` | Chapter number, when you import into an original series |
| Anything else                | Title                              |

An `info.txt` inside the folder adds the rest, one `Key: value` per line. Lists
are comma separated, and `N/A` counts as empty:

```text
Gallery ID: 12345
Title: Example Title
Alternative Title: Another Name
Artists: some artist
Groups: some circle
Types: manga
Series: naruto
Characters: sakura haruno, ino yamanaka
Tags: comedy, female:glasses
Language: english
Finished: yes
```

Values you type in the form win over the folder name and `info.txt`. Artists,
tags and the other catalog values that don't exist yet are created during the
import. Names are stored in lowercase with underscores, so `Slice of Life`
becomes `slice_of_life`.

`Series` means the work a manga parodies. To upload the official chapters of
that work, create it first under Admin → Original series and pick it on the
import page. Each folder then becomes a chapter, and a chapter number can only
exist once per series and language.

## Library folder

The manga pages and the series covers live in the library folder, which keeps
them out of the app and its container. The app serves it at `/uploads` and
keeps what is uploaded in three folders, each entry named after its title:

```
series/Naruto/cover.jpg        the cover of the series
series/Naruto/Naruto 1/        a chapter uploaded to it
series/Naruto/Volume 1.epub    a novel uploaded to it
mangas/Moon Drift/             a standalone manga
ebooks/Overlord 1.epub         a standalone ebook
```

A title taken there is numbered, as `Moon Drift (2)`. Renaming a series moves
its folder, so you can manage a series from the folder too: drop new chapters
in `series/Naruto/` and the next scan adds them to Naruto. Libraries made
before this layout, with folders named after ids, are moved to it when the
container starts (`bin/mangalixir eval "Mangalixir.Release.migrate_library()"`,
or `mix run -e "Mangalixir.LibraryLayout.migrate()"` in development).

Covers and galleries show small WebP thumbnails, served at `/thumbs` with the
path the image has under `/uploads`. Each is made the first time it is asked
for and kept in `.thumbs/` in the library folder, as the rendered pages of
the PDFs are in `.pages/`; the scan skips both. What they keep of a deleted
manga goes with it, and each scan removes what is left of the mangas moved or
deleted outside the app. Deleting either folder is safe: it is made again.
With "Make thumbnails while importing and scanning" in Settings → Storage,
they are made ahead instead, by a background job that runs after each scan
and each save of new pages, one at a time, and makes only those missing.

With Docker, the image sets `LIBRARY_PATH=/library` and the compose file mounts
a folder from the host there. The settings then show the folder but can't
change it.

Without `LIBRARY_PATH`, an admin types the absolute path of a folder on the
server in Settings → Storage. Saving another folder moves everything in the
library there, and a folder that already holds a library is refused.
In development the folder starts at `priv/static/uploads`.

### Library scan

Manga folders dropped in the library folder are added without an upload, and
their pages are read from where they are. Admin → Library scan starts a scan,
and Settings → Library scan runs one every hour (or the interval you pick).
The scan runs as background jobs.

* A folder with images is a manga, read like an import: folder name and `info.txt`.
* A CBZ, ZIP or PDF file is a manga too, named like a folder. The pages of a
  CBZ or ZIP are the images inside it, and its `ComicInfo.xml` plays the part
  of `info.txt` (title, number, writer and artists, teams, genre and tags,
  characters, language and summary). The pages of a PDF are rendered as
  images the first time they are read, with `pdftoppm`, and kept in `.pages/`
  in the library folder, cleaned up as `.thumbs/` is. PDFs need
  `poppler-utils`, which the Docker image includes; without it, the scan
  reports each PDF and leaves it alone.
* An EPUB is a light novel, read as text: the reader shows one section of the
  book at a time, with its table of contents, its illustrations and a text
  size you can change. Its title, authors, illustrators, language, subjects,
  description, cover and number in its series come from the book. The styles
  and scripts of the book are never used, so vertical Japanese text reads
  across. An EPUB with a fixed layout is a manga instead, with the images in
  its documents as pages. A book with DRM is reported and left alone.
* A folder of chapter folders or archives is an original series, created when
  missing: `Naruto/Chapter 1` and `Naruto/Chapter 1.cbz` are chapter 1 of
  Naruto. Besides the chapter names above, a chapter takes the last number of
  its name (`Naruto 001`), or the `Chapter:` of its `info.txt` or the `Number`
  of its `ComicInfo.xml`. An image next to the chapters, such as `cover.jpg`,
  is the series cover. The EPUBs of text in the folder are the novels of the
  series, listed apart from its chapters and numbered on their own:
  `Naruto/Volume 1.epub` and `Naruto/Chapter 1` live in the same series. The
  library root, `mangas/` and `ebooks/` are no series: what is directly inside
  them is a manga of its own. Each folder of `series/` is the series it is the
  folder of, even before it holds chapters.
* A folder or archive whose pages changed gets the new pages, and a moved or
  renamed one keeps its manga, found by its pages. An archive the scan can't
  read is reported and its manga kept.
* The manga of a folder that is gone is deleted. Deleting a manga deletes its
  folder too. When the whole library looks empty, as an unmounted drive does,
  the scan stops and deletes nothing.
* An id from the folder name or `info.txt` that another manga has is never
  overwritten: the manga gets another id and the scan shows a warning.

## Development

You need Elixir 1.18 and Erlang 27 (the versions are in `.tool-versions`), a
Postgres server on `localhost` that accepts `postgres`/`postgres`, and Redis on
`localhost:6379` for the background jobs (`docker run -d -p 6379:6379 redis:7`).
The tests don't need Redis. PDF mangas need the poppler tools
(`brew install poppler` or `apt install poppler-utils`); without them the PDF
tests are skipped.

`mix setup` creates the admin from two environment variables, so export them
first. Without them you get a database with the default tags and no way into
`/admin`.

```bash
export MANGALIXIR_ADMIN_EMAIL=admin@example.com
export MANGALIXIR_ADMIN_PASSWORD=change-me-please
mix setup
mix phx.server
```

To work on the lite edition, set `MANGALIXIR_EDITION=lite` in those commands,
such as `MANGALIXIR_EDITION=lite mix phx.server`. It needs neither Postgres nor
Redis, and keeps its own database (`mangalixir_lite_dev.db`) and library
(`priv/lite_uploads`).

The app is at [`localhost:4000`](http://localhost:4000). Emails sent in
development show up at `/dev/mailbox`.

Before opening a pull request, run:

```bash
mix precommit
MANGALIXIR_EDITION=lite mix precommit
```

It compiles with warnings as errors, formats, runs Credo and Sobelow, and runs
the tests with coverage. CI runs the same checks plus a dependency audit.

### Publishing a new version

With `docker login` done and your changes committed:

```bash
scripts/publish.sh louismanson
```

This pushes `louismanson/mangalixir:<version from mix.exs>` and `:latest`.
`FORCE_SSL=true scripts/publish.sh` builds an image that redirects every request
to HTTPS, which only suits an install behind a domain with HTTPS.

## License

Mangalixir is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE).
You are free to use, modify and share it for any noncommercial purpose, and
contributions are welcome. Commercial use requires the author's permission.
The software comes as is, with no warranty and no liability.
