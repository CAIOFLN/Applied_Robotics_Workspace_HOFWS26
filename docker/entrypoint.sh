#!/bin/bash
# Container entrypoint. The home directory is a host mount, so anything the
# image put there is hidden: initialise it on first run instead.
set -e

if [ ! -f "$HOME/.bashrc" ] && [ -d /etc/skel ]; then
    cp -rn /etc/skel/. "$HOME/" 2>/dev/null || true
fi
mkdir -p "$HOME/ros2_ws/src"

# rosdep cache lives in the persistent home; fetch it once, without failing offline.
if [ ! -d "$HOME/.ros/rosdep/sources.cache" ]; then
    timeout 60 rosdep update --rosdistro jazzy >/dev/null 2>&1 \
        || echo "entrypoint: 'rosdep update' failed (offline?). Run it manually later." >&2
fi

exec "$@"
