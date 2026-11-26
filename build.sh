#!/bin/bash
# Build the development image, then clone the workspace repositories.
#
#   ./build.sh                 build (uses the Docker layer cache)
#   ./build.sh --no-cache      any extra arguments are passed to `docker build`
set -euo pipefail

# shellcheck source=docker/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/docker/common.sh"

# Host groups whose GIDs reach the container (run.sh, NVIDIA runtime), as name:gid.
HOST_GROUPS=""
for group in video i2c dialout plugdev render debug gpio; do
    gid=$(getent group "$group" | cut -d: -f3)
    if [ -n "$gid" ]; then HOST_GROUPS+="$group:$gid "; fi
done

echo "Building image '$IMAGE_NAME' for user $CONTAINER_USER ($(id -u):$(id -g))..."
docker build \
    --build-arg USERNAME="$CONTAINER_USER" \
    --build-arg USER_UID="$(id -u)" \
    --build-arg USER_GID="$(id -g)" \
    --build-arg HOST_GROUPS="$HOST_GROUPS" \
    --tag "$IMAGE_NAME" \
    "$@" \
    "$REPO_ROOT"

mkdir -p "$HOST_WORKSPACE_SRC"
"$REPO_ROOT/clone_repos.sh"

echo "Done. Start the container with ./run.sh"
