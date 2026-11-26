#!/bin/bash
# Build the development image, then clone the workspace repositories.
#
#   ./build.sh                 build (uses the Docker layer cache)
#   ./build.sh --no-cache      any extra arguments are passed to `docker build`
set -euo pipefail

# shellcheck source=docker/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/docker/common.sh"

echo "Building image '$IMAGE_NAME' for user $CONTAINER_USER ($(id -u):$(id -g))..."
docker build \
    --build-arg USERNAME="$CONTAINER_USER" \
    --build-arg USER_UID="$(id -u)" \
    --build-arg USER_GID="$(id -g)" \
    --tag "$IMAGE_NAME" \
    "$@" \
    "$REPO_ROOT"

mkdir -p "$HOST_WORKSPACE_SRC"
"$REPO_ROOT/clone_repos.sh"

echo "Done. Start the container with ./run.sh"
