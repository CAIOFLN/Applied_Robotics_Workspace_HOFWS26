#!/bin/bash
# Runs on the host (called by build.sh). Clones the project's ROS 2 packages with
# `git clone` into container_home/ros2_ws/src, the workspace inside the mounted
# container home. A repository that is already cloned is left as it is.
set -euo pipefail

# shellcheck source=docker/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/docker/common.sh"

# clone_repo <url> <branch> <directory name under src>
clone_repo() {
    local url=$1 branch=$2 name=$3
    local dest="$HOST_WORKSPACE_SRC/$name"
    if [ -d "$dest/.git" ]; then
        echo "Skipping $name: already cloned at $dest"
        return
    fi
    echo "Cloning $url ($branch) into $dest..."
    git clone --branch "$branch" "$url" "$dest"
}

mkdir -p "$HOST_WORKSPACE_SRC"

# Folder named after the ROS 2 package it contains.
clone_repo git@github.com:melissahammouche/Applied-Robotics.git real_robot appliedrobotics
