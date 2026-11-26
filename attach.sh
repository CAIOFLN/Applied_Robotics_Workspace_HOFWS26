#!/bin/bash
# Open another shell in the running development container.
#
#   ./attach.sh              interactive login shell
#   ./attach.sh "<cmd>"      run the command in a login shell, then stay in it
set -euo pipefail

# shellcheck source=docker/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/docker/common.sh"

if ! docker container inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    echo "The container '$CONTAINER_NAME' is not running. Start it with ./run.sh"
    exit 1
fi

if (($# > 0)); then
    docker exec -it --workdir "$CONTAINER_WORKDIR" "$CONTAINER_NAME" \
        /bin/bash -lc "$(printf '%s\n' "$@")"$'\n''exec bash'
else
    docker exec -it --workdir "$CONTAINER_WORKDIR" "$CONTAINER_NAME" /bin/bash -l
fi
