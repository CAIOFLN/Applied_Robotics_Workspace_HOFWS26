# Applied-Robotics
Multi-robot system where two UGVs cooperatively explore and map an unknown indoor environment. Features autonomous allocation of exploration targets, map merging and information exchange between robots, coordinated navigation to avoid redundant exploration, and dynamic task reallocation if a robot gets stuck or fails.

This repository provides the **development environment**: a ROS 2 Jazzy Docker image that runs on each robot's Jetson Orin Nano (Ubuntu 24.04, arm64). Both robots use the same image and scripts; only `.env` differs.

## Files

| File | Purpose |
|---|---|
| `Dockerfile` | ROS 2 Jazzy image (base pinned by digest), user created from host UID/GID |
| `build.sh` | Builds the image, then runs `clone_repos.sh` |
| `clone_repos.sh` | Host script that clones packages into `container_home/ros2_ws/src` (empty for now) |
| `run.sh` | Starts the container with devices, GPU, host networking and X11 |
| `attach.sh` | Opens another shell in the running container |
| `host_setup.sh` | One-time host setup (udev rules, groups, chrony, checks) |
| `.env.example` | Per-robot values; copy to `.env` |
| `docker/` | Entrypoint, shell environment and shared script settings |
| `container_home/` | Persistent container home (created on first build/run, git-ignored) |

## Quick start

```bash
./host_setup.sh            # once per robot, on the host (sudo)
cp .env.example .env       # if host_setup.sh did not already; set ROBOT_NAME=ugv1 / ugv2
./build.sh                 # build the image, then clone the workspace repos
./run.sh                   # interactive shell; container removed on exit
./attach.sh                # another terminal in the running container
```

`./run.sh "<cmd>" ...` starts the container in the background, runs the commands in a login shell and leaves you in that shell. It runs until you stop it with `docker stop applied_robotics_jazzy`. `./attach.sh "<cmd>"` does the same in a container that is already running.

Only one container runs at a time, with the fixed name `applied_robotics_jazzy`. If it is already running, `run.sh` says so and exits. Use `attach.sh` instead.

Pass extra arguments to `docker build` through `build.sh`, for example `./build.sh --no-cache`.

## Inside the container

- User: the host user, with the same UID/GID. Files in the workspace are owned by you, not root.
- Home: `container_home/` in this repo is mounted at `/home/<user>`. The first run copies `/etc/skel` into it and runs `rosdep update`, which is skipped with a warning if there is no network.
- ROS environment: `/opt/ros/jazzy` is sourced from `/etc/profile.d` and `/etc/bash.bashrc`, not from `~/.bashrc`. The workspace overlay `~/ros2_ws/install/setup.bash` is sourced too once it exists.
- Workspace: `~/ros2_ws` (on the host, `container_home/ros2_ws`), with an empty `src/`. Build it with:

  ```bash
  cd ~/ros2_ws
  rosdep install --from-paths src --ignore-src -y
  colcon build --symlink-install
  ```

  Packages that `rosdep install` adds live only in the running container. To make them permanent, add them to the `Dockerfile`.

### What `run.sh` provides

| Need | How |
|---|---|
| Camera (USB, survives reconnects) | `/dev` bind-mounted and `--privileged`, so new device nodes appear in the container; host groups `video` and `plugdev` |
| I2C / PCA9685 | `/dev/i2c-*` through `/dev`; host group `i2c` |
| Network, ROS 2 between robots | `--network host`, `--ipc host`; no localhost-only setting, no DDS profile |
| GPU | `--runtime nvidia` (Jetson), `NVIDIA_DRIVER_CAPABILITIES=all` |
| GUI (RViz, Gazebo) | `DISPLAY`, `/tmp/.X11-unix`, `xhost +SI:localuser:<user>` and `.Xauthority`, used only when a display or file exists; headless over SSH works |

Groups are added by the host's numeric GID, and only if the group exists on the host: `video`, `i2c`, `dialout`, `plugdev`, `render`. The container may print `groups: cannot find name for group ID ...`. This is harmless: the IDs are correct, the names just don't exist in the image.

## Per-robot configuration (`.env`)

| Variable | Meaning |
|---|---|
| `ROBOT_NAME` | `ugv1` or `ugv2`; exported in the container for namespacing |
| `ROS_DOMAIN_ID` | Must be the same on both robots |
| `RMW_IMPLEMENTATION` | Must be the same on both robots (`rmw_fastrtps_cpp` default; Cyclone DDS and Zenoh are installed) |
| `PCA9685_I2C_BUS`, `PCA9685_I2C_ADDRESS` | Still unknown; find them with `i2cdetect` |

Optional: `IMAGE_NAME`, `CONTAINER_NAME`.

## Image contents

Base image: `ros:jazzy-ros-base-noble`, pinned by its multi-arch digest in the `Dockerfile`. Every ROS package was checked against the **arm64** index of `packages.ros.org` (Ubuntu noble) on 2026-11-26.

| Area | Packages |
|---|---|
| ROS 2 | `ros-jazzy-desktop` (RViz 2, rqt, demos) |
| Simulation | `ros-jazzy-ros-gz` (Gazebo **Harmonic**, the Jazzy pairing, through the vendor packages), `ros-jazzy-gz-ros2-control` |
| Navigation | `navigation2`, `nav2-bringup`, `nav2-smac-planner` (Hybrid-A*), `nav2-mppi-controller` (Ackermann model) |
| SLAM / odometry | `rtabmap-ros` (RGB-D visual odometry and SLAM, the default), `slam-toolbox` (alternative), `robot-localization`, `imu-filter-madgwick`, `octomap-server` |
| Depth → scan | `depthimage-to-laserscan`, `pointcloud-to-laserscan` |
| RealSense | `librealsense2` 2.59 (RSUSB backend, no kernel patch), `realsense2-camera` 4.59, `realsense2-description` |
| Vehicle / control | `ackermann-msgs`, `ros2-control`, `ros2-controllers`, `twist-mux`, `teleop-twist-keyboard`, `teleop-twist-joy`, `joy` |
| Robot model / TF | `xacro`, `robot-state-publisher`, `joint-state-publisher`, `tf2-tools`, `rqt-tf-tree` |
| Images / data | `image-transport-plugins` (compressed images for Wi-Fi), `image-proc`, `depth-image-proc`, `topic-tools`, `rosbag2-storage-mcap`, `foxglove-bridge` |
| Middleware | `rmw-cyclonedds-cpp`, `rmw-zenoh-cpp` (Fast DDS comes with the base image) |
| I2C / PCA9685 | `i2c-tools`, `libi2c-dev`, `python3-smbus`, `python3-smbus2`; pip, pinned: `adafruit-circuitpython-pca9685==3.4.22`, `adafruit-circuitpython-servokit==1.3.24`, `adafruit-blinka==10.4.0`, `Jetson.GPIO==2.1.13` |
| Dev tools | `colcon` (+ mixin), `rosdep`, `vcstool`, `git`, `build-essential`, `cmake`, `gdb`, `vim`, `nano`, `tmux`, `htop`, `usbutils`, `v4l-utils`, `mesa-utils`, network tools, `sudo` (no password) |

**Not available for arm64 on Jazzy:** `ros-jazzy-explore-lite` and `ros-jazzy-multirobot-map-merge` (m-explore) have no binary packages. They are not needed for this environment. If the project uses them later, add their source repositories to `clone_repos.sh` and build them in the workspace, or use alternatives: RTAB-Map's multi-session mapping for map merging, or a custom frontier node for exploration.

### Reproducibility notes

- The base image is pinned by digest, and the pip packages by version.
- The ROS apt packages are not pinned. `packages.ros.org` keeps only the latest sync, so pinned versions would stop resolving. Rebuilding later can pull newer patch releases. To freeze them, build both robots from the same image (`docker save` / `docker load`) or point apt at a dated ROS snapshot.
- Nothing is installed by hand in a running container. Add every dependency to the `Dockerfile`.

## Host setup (each robot)

`./host_setup.sh` scripts steps 1–5:

1. **RealSense udev rule**: `/etc/udev/rules.d/99-realsense-libusb.rules` lets the non-root user use the camera over libusb. Replug the camera afterwards.
2. **I2C permissions**: `/dev/i2c-*` gets group `i2c` with mode 0660.
3. **Groups**: adds the host user to `video`, `i2c`, `dialout`, `plugdev` and `docker`. Log out and back in afterwards.
4. **Time sync**: installs and enables `chrony`. With internet, both robots sync to NTP. On an offline network, make one robot the server and point the other at it:
   - Server, `/etc/chrony/chrony.conf`: `local stratum 10` and `allow <subnet>`
   - Client: `server <server-ip> iburst`
   - Then `sudo systemctl restart chrony` and check with `chronyc tracking`
5. **NVIDIA runtime check**: needs `nvidia-container-toolkit` and a Docker `nvidia` runtime. On `ugv2` both are present: toolkit 1.19.1, L4T R39.2.1.

Manual steps:

- Copy `.env.example` to `.env` and set `ROBOT_NAME`. The script creates `.env` if it is missing.
- Use the same `ROS_DOMAIN_ID` and `RMW_IMPLEMENTATION` on both robots, on the same subnet. Multicast must be allowed on the Wi-Fi network for DDS discovery. Otherwise use Zenoh or a DDS discovery server.
- Find the PCA9685 bus and address with `i2cdetect -l` and `i2cdetect -y <bus>`.
- Check the JetPack version with `cat /etc/nv_tegra_release`. `ugv2` reports R39.2.1.
