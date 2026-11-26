#!/bin/bash
# Start the Livox container (MID-360, Insta360 Link, GPS RTK, SLAM and Nav2).
#
#   ./docker/run.sh                  interactive shell; the container is removed on exit
#   ./docker/run.sh "<cmd>" ...      start it in the background, run the commands
#                                    in a login shell, then stay in that shell
#
# Open more terminals in it with ./docker/attach.sh.

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

CONTAINER_LABEL="ros2_humble-am-slam-nav-livox"
CONTAINER_ALIAS="humble-am-slam-nav-livox"
ROS_DOMAIN_ID_VALUE="${ROS_DOMAIN_ID:-0}"
# As the boot services (service/service.env, service/fastdds_profile.xml):
# ROS traffic on loopback only, with large buffers; the Go2W driver reaches
# the robot through scripts/setup_cyclonedds.sh.

# Container paths
CONTAINER_USER_HOME=/home/$USER
CONTAINER_WORKDIR=$CONTAINER_USER_HOME/ros2_ws
CONTAINER_SCRIPTS=$CONTAINER_WORKDIR/scripts
CONTAINER_XAUTHORITY=/tmp/.Xauthority

# Host paths
HOST_USER_HOME=$REPO_ROOT/docker/container/$CONTAINER_ALIAS/home/$USER
HOST_WORKDIR=$HOST_USER_HOME/ros2_ws
HOST_SCRIPTS=$REPO_ROOT/scripts
HOST_MAPS=$HOME/maps_amt

# The repository itself, mounted at the same path it has on the host so a
# path that works outside the container works inside it unchanged. Without
# this, anything under am_inspection (maps/, docs/, ...) simply does not
# exist to the ROS nodes, and map_server answers "no such file" for a map
# that is plainly there on the host.
HOST_REPO=$REPO_ROOT
CONTAINER_REPO=$CONTAINER_USER_HOME/$(basename "$HOST_REPO")

if docker container inspect "$CONTAINER_LABEL" >/dev/null 2>&1; then
    echo "The container '$CONTAINER_LABEL' is already running. Use ./docker/attach.sh to open another terminal in it."
    exit 1
fi

# Creating useful folders in host
mkdir -p "$HOST_USER_HOME"
mkdir -p "$HOST_WORKDIR"
mkdir -p "$HOST_MAPS"

# Automatically detect NVIDIA's GPU and try to use it
if [ -z "$(lspci | grep NVIDIA)" ]; then
    USE_GPUS=""
    echo "NVIDIA's GPU WAS NOT detected."
else
    USE_GPUS="--gpus all"
    echo "NVIDIA's GPU WAS detected. Activating '--gpus all' flag."
fi

KERNEL_VERSION=$(uname -r | cut -d '-' -f1)
if [[ "$(printf '%s\n' "4.6" "$KERNEL_VERSION" | sort -V | head -n1)" == "4.6" ]]; then
    OOM_FLAG="--oom-kill-disable"
else
    echo "Warning: Kernel < 4.6, skipping --oom-kill-disable"
    OOM_FLAG=""
fi

# Serial devices (GPS), cameras (Insta360 Link) and the joystick.
GROUP_ARGS=(--group-add dialout --group-add video)
INPUT_GID=$(getent group input | cut -d: -f3)
[ -n "$INPUT_GID" ] && GROUP_ARGS+=(--group-add "$INPUT_GID")

xhost +local:

if (($# > 0)); then
    DOCKER_RUN_FLAGS=(-d)
    CONTAINER_START_COMMAND=(tail -f /dev/null)
else
    DOCKER_RUN_FLAGS=(-it)
    CONTAINER_START_COMMAND=()
fi

docker run "${DOCKER_RUN_FLAGS[@]}" --rm \
    $USE_GPUS \
    --user $(id -u):$(id -g) \
    "${GROUP_ARGS[@]}" \
    --env="DISPLAY=$DISPLAY" \
    --env="QT_X11_NO_MITSHM=1" \
    --env="LIBGL_ALWAYS_SOFTWARE=0" \
    --env="NVIDIA_VISIBLE_DEVICES=all" \
    --env="NVIDIA_DRIVER_CAPABILITIES=all" \
    --env="ROS_DOMAIN_ID=$ROS_DOMAIN_ID_VALUE" \
    --env="ROS_LOCALHOST_ONLY=0" \
    --env="FASTRTPS_DEFAULT_PROFILES_FILE=/etc/am/fastdds_profile.xml" \
    --volume="$REPO_ROOT/docker/service/fastdds_profile.xml:/etc/am/fastdds_profile.xml:ro" \
    --env="XAUTHORITY=$CONTAINER_XAUTHORITY" \
    --network="host" \
    --ipc="host" \
    --privileged \
    $OOM_FLAG \
    --volume="$HOST_USER_HOME:$CONTAINER_USER_HOME:rw" \
    --volume="/etc/group:/etc/group:ro" \
    --volume="/etc/passwd:/etc/passwd:ro" \
    --volume="/etc/shadow:/etc/shadow:ro" \
    --volume="/etc/sudoers.d:/etc/sudoers.d:ro" \
    --volume="/tmp/.X11-unix:/tmp/.X11-unix:rw" \
    --volume="$HOST_WORKDIR:$CONTAINER_WORKDIR:rw" \
    --volume="$HOST_SCRIPTS:$CONTAINER_SCRIPTS:rw" \
    --volume="$HOST_MAPS:$CONTAINER_USER_HOME/maps_amt:rw" \
    --volume="$HOST_REPO:$CONTAINER_REPO:rw" \
    --volume="$HOME/.Xauthority:$CONTAINER_XAUTHORITY:ro" \
    --name="$CONTAINER_LABEL" \
    --volume="/dev:/dev:rw" \
    --workdir="$CONTAINER_WORKDIR" \
    leggedroboticsusp/legged-ws:ros2-$CONTAINER_ALIAS \
    "${CONTAINER_START_COMMAND[@]}"

if (($# > 0)); then
    COMMAND_SCRIPT=$(printf '%s\n' "$@")
    docker exec -it \
        --workdir="$CONTAINER_WORKDIR" \
        "$CONTAINER_LABEL" \
        /bin/bash -lc "${COMMAND_SCRIPT}"$'\n''exec bash'
fi