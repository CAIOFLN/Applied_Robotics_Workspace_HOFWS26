#!/bin/bash
# Runs on the host (called by build.sh). Clones the project's ROS 2 packages with
# `git clone` into container_home/ros2_ws/src, the workspace inside the mounted
# container home. No repositories exist yet; add them here, pinned to a tag or commit.
