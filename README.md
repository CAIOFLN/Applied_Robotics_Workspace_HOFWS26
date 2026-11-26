# Applied-Robotics

Two UGVs cooperatively explore and map an unknown indoor environment. This repo holds the ROS 2 Jazzy Docker environment that runs on each robot's Jetson Orin Nano. Both robots use the same setup; only `.env` differs.

## Usage

```bash
./host_setup.sh   # once per robot, on the host
./build.sh        # build the image, then run clone_repos.sh
./run.sh          # start the container (removed on exit)
./attach.sh       # extra terminal in the running container
```

`./run.sh "<cmd>"` runs the command in the container and leaves you in a shell there.

The container home is `container_home/` (git-ignored), with the workspace at `~/ros2_ws`. To build the workspace:

```bash
rosdep install --from-paths src --ignore-src -y
colcon build --symlink-install
```

Add permanent dependencies to the `Dockerfile`, not to the running container.

## Scripts

| Script | What it does |
|---|---|
| `host_setup.sh` | Prepares the robot's host system; see [Host setup](#host-setup) |
| `build.sh` | Builds the image with your user's UID/GID, creates `container_home/ros2_ws/src` and runs `clone_repos.sh` |
| `clone_repos.sh` | Clones the project's packages into `ros2_ws/src` (empty for now) |
| `run.sh` | Starts the container with camera, I2C, GPU, host network and GUI access |
| `attach.sh` | Opens another shell in the running container |

## Configuration (`.env`)

| Variable | Value |
|---|---|
| `ROBOT_NAME` | `ugv1` or `ugv2` |
| `ROS_DOMAIN_ID` | Same on both robots |
| `RMW_IMPLEMENTATION` | Same on both robots (default `rmw_fastrtps_cpp`) |
| `PCA9685_I2C_BUS`, `PCA9685_I2C_ADDRESS` | From `i2cdetect` |

## Host setup

Run `./host_setup.sh` once per robot, on the host (not in the container). It needs sudo and is safe to run again. It does the following:

1. **Camera access:** writes `/etc/udev/rules.d/99-realsense-libusb.rules` so a non-root user can open the RealSense (Intel USB vendor `8086`). Replug the camera afterwards.
2. **I2C access:** creates the `i2c` group if it is missing and writes `/etc/udev/rules.d/60-i2c.rules`, which gives that group read/write access to `/dev/i2c-*` (needed for the PCA9685).
3. **Groups:** adds your user to `video`, `i2c`, `dialout`, `plugdev` and `docker`. `run.sh` passes these groups to the container. Log out and back in if any were added.
4. **Time sync:** installs `chrony` and enables it at boot, so both robots' clocks match and ROS doesn't drop each other's messages as too old.
5. **GPU check:** checks that Docker has the `nvidia` runtime and prints how to install it if not. It installs nothing here.
6. **Config file:** copies `.env.example` to `.env` if `.env` doesn't exist yet.

Manual steps:

- Set `ROBOT_NAME` in `.env`.
- Allow multicast on the Wi-Fi network so ROS 2 discovery works.
- Without internet, make one robot the time server: on the server add `local stratum 10` and `allow <subnet>` to `/etc/chrony/chrony.conf`; on the other robot add `server <ip> iburst`.
