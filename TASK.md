# Task: development environment

Read `CLAUDE.md` for the project and hardware context.

## Scope

Set up the **development environment only**: `Dockerfile`, `build.sh`, `clone_repos.sh`, `run.sh`, `attach.sh` and a README.

- Do not implement ROS packages, nodes, navigation configuration, exploration, map merging or task allocation.
- **Do not test anything inside the container.** Do not start it, run nodes or access the hardware. The user does all runtime testing.

## Docker environment

### Image contents

- ROS 2 Jazzy
- Gazebo (the version paired with Jazzy, Harmonic) and `ros_gz`
- The most common packages for autonomous navigation and SLAM, such as Nav2. List the ones you chose in the README.
- RealSense driver and ROS 2 wrapper
- PCA9685 / I2C tools and libraries
- RViz and common development tools (`colcon`, `rosdep`)

Verify that every package exists for **arm64** on Jazzy before adding it. If one is missing, tell the user and propose an alternative. Do not silently drop it.

### Scripts

- `build.sh`: builds the image, then calls `clone_repos.sh`
- `clone_repos.sh`: will add packages to `ros2_ws/src` with `git clone`. Create it empty for now
- `run.sh`: starts the container with all required permissions
- `attach.sh`: opens a shell in the running container

Follow the approach in `./run_example.sh`, taken from a previous project (ROS 2 Humble on a different robot). Read it first. If the file is missing, ask for it.

Reuse:

- Fixed container name, with a clear message if it is already running
- Creating host folders before `docker run`
- `./run.sh` for an interactive shell, `./run.sh "<cmd>"` to run commands and stay in the shell
- `--user` with host UID/GID, `--network host`, `--ipc host`, `--privileged`, `/dev` mounted
- X11 forwarding

Do not copy:

- Mounts of `/etc/passwd`, `/etc/shadow`, `/etc/group` and `/etc/sudoers.d`. Create the user in the image from UID/GID build arguments instead.
- `--gpus all` detected through `lspci`. Use `--runtime nvidia` on the Jetson.
- `--oom-kill-disable`
- The Fast DDS profile and `ROS_LOCALHOST_ONLY`. ROS traffic must reach the other robot.
- Project-specific paths, image names and devices (Livox, Insta360, GPS, `maps_amt`)

Adapt:

- Add device groups (`video`, `i2c`, `dialout`) by the host's numeric GID, only if the group exists.
- Run `xhost` and mount `.Xauthority` only when a display and the file are available.

`run.sh` must provide:

- Camera access (USB and video devices, still working after the camera reconnects)
- I2C access to control the PCA9685
- Host networking, for internet access and ROS 2 communication between robots
- NVIDIA runtime for GPU access
- GUI forwarding for RViz and Gazebo, without failing when no display is present (headless over SSH)

### Persistent home

- Mount the container's home directory to a folder inside this repository.
- Run as a non-root user whose UID/GID match the host user, so files are not owned by root. This user needs access to the I2C and video devices.
- The mount hides anything the image placed in that directory, so install software and configuration elsewhere, or initialize the folder on first run.
- Add build outputs, caches, logs and shell history to `.gitignore`.

### Reproducibility

- All dependencies go in the `Dockerfile`. Nothing is installed by hand in a running container.
- Pin the base image and any source dependencies to specific versions or commits.
- Read per-robot values from an untracked `.env` file, and commit a `.env.example`.
- Document any step that must be done on the host (udev rules, kernel patches, time sync) and script it where possible.

## ROS 2 workspace

- The workspace is `ros2_ws`, inside the persistent container home, with an empty `src/` folder.
- `build.sh` must call `clone_repos.sh` after a successful image build.
- **No repositories exist yet.** `clone_repos.sh` contains only the shebang and a comment explaining its purpose. The user will fill it in later. Do not add placeholder repositories or invent URLs.
- `clone_repos.sh` runs on the host and clones into the `ros2_ws/src` folder inside the mounted container home. Create that folder before calling it.
- The image build and the scripts must work with an empty workspace and must not depend on any source code in it.
- Keep downloaded repositories and the `build/`, `install/` and `log/` folders out of this repository's Git history.
- The container must have `git` and the tools needed to resolve dependencies and build the workspace later (`rosdep`, `colcon`).

## Done when

1. `Dockerfile`, `build.sh`, `clone_repos.sh`, `run.sh`, `attach.sh`, `.env.example`, `.gitignore` and the README exist.
2. The shell scripts are executable and pass a syntax check (`bash -n`).
3. `./build.sh` succeeds, if Docker is available. Otherwise, say that the build was not verified.
4. The README explains how to build, run and attach, and lists the host setup steps.

Report what you did not verify.