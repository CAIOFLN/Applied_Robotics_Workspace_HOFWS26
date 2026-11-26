#!/bin/bash
# Start the development container.
#
#   ./run.sh                 interactive shell; the container is removed on exit
#   ./run.sh "<cmd>" ...     start it in the background, run the commands in a
#                            login shell, then stay in that shell
#
# Open more terminals in it with ./attach.sh.
set -uo pipefail

# shellcheck source=docker/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/docker/common.sh"

if docker container inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    echo "The container '$CONTAINER_NAME' is already running. Use ./attach.sh to open another terminal in it."
    exit 1
fi

if ! docker image inspect "$IMAGE_NAME" >/dev/null 2>&1; then
    echo "Image '$IMAGE_NAME' not found. Build it first with ./build.sh"
    exit 1
fi

# Host folders for the persistent home and the workspace.
mkdir -p "$HOST_WORKSPACE_SRC"

# Device groups by numeric host GID, only if the group exists on the host.
# video: cameras (/dev/video*), i2c: PCA9685 (/dev/i2c-*), dialout: serial,
# plugdev: RealSense over libusb (see host_setup.sh), render: GPU render nodes.
GROUP_ARGS=()
for group in video i2c dialout plugdev render; do
    gid=$(getent group "$group" | cut -d: -f3)
    if [ -n "$gid" ]; then
        GROUP_ARGS+=(--group-add "$gid")
    else
        echo "Note: host group '$group' does not exist, not added."
    fi
done

# NVIDIA runtime (Jetson). Fall back gracefully if it is not installed.
RUNTIME_ARGS=()
if docker info --format '{{json .Runtimes}}' 2>/dev/null | grep -q '"nvidia"'; then
    RUNTIME_ARGS+=(--runtime nvidia --env NVIDIA_VISIBLE_DEVICES=all --env NVIDIA_DRIVER_CAPABILITIES=all)
else
    echo "Warning: Docker has no 'nvidia' runtime; starting without GPU access."
fi

# X11 forwarding, only when a display is available (works headless over SSH).
X11_ARGS=()
if [ -n "${DISPLAY:-}" ]; then
    X11_ARGS+=(--env "DISPLAY=$DISPLAY" --env QT_X11_NO_MITSHM=1)
    [ -d /tmp/.X11-unix ] && X11_ARGS+=(--volume /tmp/.X11-unix:/tmp/.X11-unix:rw)
    if command -v xhost >/dev/null 2>&1; then
        xhost +SI:localuser:"$(id -un)" >/dev/null 2>&1 \
            || echo "Note: xhost failed; GUI apps may not be able to open windows."
    fi
    XAUTH_FILE="${XAUTHORITY:-$HOME/.Xauthority}"
    if [ -f "$XAUTH_FILE" ]; then
        X11_ARGS+=(--volume "$XAUTH_FILE:/tmp/.Xauthority:ro" --env XAUTHORITY=/tmp/.Xauthority)
    fi
else
    echo "No DISPLAY set: running headless (no GUI forwarding)."
fi

if (($# > 0)); then
    DOCKER_RUN_FLAGS=(-d)
    CONTAINER_START_COMMAND=(tail -f /dev/null)
else
    DOCKER_RUN_FLAGS=(-it)
    CONTAINER_START_COMMAND=()
fi

docker run "${DOCKER_RUN_FLAGS[@]}" --rm \
    --name "$CONTAINER_NAME" \
    --hostname "$(hostname)" \
    --user "$(id -u):$(id -g)" \
    "${GROUP_ARGS[@]}" \
    "${RUNTIME_ARGS[@]}" \
    "${X11_ARGS[@]}" \
    --network host \
    --ipc host \
    --privileged \
    --volume /dev:/dev:rw \
    --volume "$HOST_HOME:$CONTAINER_HOME:rw" \
    --env "HOME=$CONTAINER_HOME" \
    --env "ROBOT_NAME=$ROBOT_NAME" \
    --env "ROS_DOMAIN_ID=$ROS_DOMAIN_ID" \
    --env "RMW_IMPLEMENTATION=$RMW_IMPLEMENTATION" \
    --env "PCA9685_I2C_BUS=${PCA9685_I2C_BUS:-}" \
    --env "PCA9685_I2C_ADDRESS=${PCA9685_I2C_ADDRESS:-}" \
    --workdir "$CONTAINER_WORKDIR" \
    "$IMAGE_NAME" \
    "${CONTAINER_START_COMMAND[@]}"
status=$?

if (($# > 0)) && ((status == 0)); then
    COMMAND_SCRIPT=$(printf '%s\n' "$@")
    docker exec -it \
        --workdir "$CONTAINER_WORKDIR" \
        "$CONTAINER_NAME" \
        /bin/bash -lc "${COMMAND_SCRIPT}"$'\n''exec bash'
fi
exit $status
