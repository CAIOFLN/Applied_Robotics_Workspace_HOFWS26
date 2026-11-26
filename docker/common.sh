# Shared settings for build.sh, run.sh and attach.sh. Sourced, not executed.

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

# Per-robot values (untracked). See .env.example.
if [ -f "$REPO_ROOT/.env" ]; then
    set -a
    # shellcheck disable=SC1091
    . "$REPO_ROOT/.env"
    set +a
fi

ROBOT_NAME="${ROBOT_NAME:-ugv}"
ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-0}"
RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}"

IMAGE_NAME="${IMAGE_NAME:-applied-robotics:jazzy}"
CONTAINER_NAME="${CONTAINER_NAME:-applied_robotics_jazzy}"

CONTAINER_USER="$(id -un)"
CONTAINER_HOME="/home/$CONTAINER_USER"
CONTAINER_WORKDIR="$CONTAINER_HOME/ros2_ws"

# Persistent container home inside this repository (git-ignored).
HOST_HOME="$REPO_ROOT/container_home"
HOST_WORKSPACE_SRC="$HOST_HOME/ros2_ws/src"
