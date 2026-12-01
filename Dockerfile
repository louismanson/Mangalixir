# This file is based on these images:
#
#   - https://hub.docker.com/r/hexpm/elixir/tags - for the builder image
#     E.g.: docker.io/hexpm/elixir:1.20.2-erlang-27.0.1-debian-trixie-20260713-slim
#   - https://hub.docker.com/_/debian/tags?name=trixie-20260713-slim - for the runner image
#     E.g.: docker.io/debian:trixie-20260713-slim
#
# Find builder and runner images on Docker Hub or on Hex's Build Server (Bob):
#
#   - https://bob.hex.pm/docker?repo=hexpm/elixir&os=debian&sort=elixir_version,erlang_version,os_version
#
# Builder and runner use the same Debian version, so the NIFs built here
# (bcrypt, lazy_html) link against the same libraries at runtime.

ARG ELIXIR_VERSION=1.20.2
ARG OTP_VERSION=27.0.1
ARG DEBIAN_VERSION=trixie-20260713-slim

ARG BUILDER_IMAGE="docker.io/hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"
ARG RUNNER_IMAGE="docker.io/debian:${DEBIAN_VERSION}"

FROM ${BUILDER_IMAGE} AS builder

# git fetches the heroicons dependency.
RUN apt-get update \
  && apt-get install -y --no-install-recommends build-essential git \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /app

RUN mix local.hex --force \
  && mix local.rebar --force

ENV MIX_ENV="prod"

# The BEAM JIT can crash under QEMU when building the arm64 image on an amd64
# host (or the other way round). This only affects the build stage.
ENV ERL_FLAGS="+JPperf true"

# FORCE_SSL=true redirects every request to HTTPS. Leave it empty for a NAS
# reached over plain HTTP on the local network.
ARG FORCE_SSL=""

COPY mix.exs mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config

# Compile-time config goes in before the deps compile, so a change to it
# recompiles them.
COPY config/config.exs config/${MIX_ENV}.exs config/
RUN mix deps.compile

RUN mix assets.setup

COPY priv priv
COPY lib lib

RUN mix compile

COPY assets assets
RUN mix assets.deploy

# Changes to config/runtime.exs don't require recompiling the code.
COPY config/runtime.exs config/

COPY rel rel
# The build-time cookie would be shared by every pull; rel/env.sh.eex
# generates one per install instead.
RUN mix release \
  && rm "_build/${MIX_ENV}/rel/mangalixir/releases/COOKIE"

FROM ${RUNNER_IMAGE} AS final

# poppler-utils reads the pages of the PDF mangas.
RUN apt-get update \
  && apt-get install -y --no-install-recommends libstdc++6 openssl libncurses6 locales ca-certificates poppler-utils \
  && rm -rf /var/lib/apt/lists/*

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen \
  && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

WORKDIR "/app"
RUN mkdir -p /app/data /library

ENV MIX_ENV="prod"
ENV PORT="4000"
# The secret key and the Erlang cookie generated on the first start.
ENV DATA_DIR="/app/data"
# The manga pages and series covers. Settings → Storage shows it but can't change it.
ENV LIBRARY_PATH="/library"
# The release writes here, so any PUID can run it.
ENV RELEASE_TMP="/tmp"
ENV HOME="/tmp"
# The user that owns the files in the library. Match it with the owner of the
# host folder mounted at /library (`id` on the NAS shows it).
ENV PUID="1000"
ENV PGID="1000"

EXPOSE 4000
VOLUME ["/app/data", "/library"]

COPY --from=builder /app/_build/${MIX_ENV}/rel/mangalixir ./

# The entrypoint starts as root only to hand /app/data to PUID:PGID, then
# drops to that user before the app starts.
ENTRYPOINT ["/app/bin/docker-entrypoint"]
CMD ["/app/bin/start"]
