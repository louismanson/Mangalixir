#!/bin/sh
set -eu

cd -P -- "$(dirname -- "$0")/.."

user="${1:-${DOCKERHUB_USER:-louismanson}}"

if [ -n "$(git status --porcelain)" ]; then
  echo "Commit or stash your changes first; the image is tagged with the commit." >&2
  exit 1
fi

image="$user/mangalixir"
sha="$(git rev-parse --short HEAD)"
version="$(sed -n 's/^ *version: "\(.*\)",$/\1/p' mix.exs)"

if ! docker buildx inspect mangalixir >/dev/null 2>&1; then
  docker buildx create --name mangalixir --driver docker-container >/dev/null
fi

docker buildx build \
  --builder mangalixir \
  --platform linux/amd64,linux/arm64 \
  --build-arg FORCE_SSL="${FORCE_SSL:-}" \
  --tag "$image:$sha" \
  --tag "$image:$version" \
  --tag "$image:latest" \
  --push \
  .

echo "Pushed $image:$sha, $image:$version and $image:latest"
