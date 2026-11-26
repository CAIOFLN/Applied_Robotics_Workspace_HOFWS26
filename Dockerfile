# Applied-Robotics development image: ROS 2 Jazzy on Ubuntu 24.04 (arm64, Jetson Orin Nano).
#
# Built by ./build.sh, which passes the host user's name, UID and GID so files
# written to the mounted home are owned by the host user.

# Multi-arch index digest of ros:jazzy-ros-base-noble (2026-11-20). Update deliberately.
ARG BASE_IMAGE=ros:jazzy-ros-base-noble@sha256:5147d3ae250ce754afd399f6bfec15b33dd4e473ca357e30432a3182031bfad6
FROM ${BASE_IMAGE}

ARG USERNAME=ros
ARG USER_UID=1000
ARG USER_GID=1000

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    ROS_DISTRO=jazzy

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# --- ROS 2 desktop, Gazebo Harmonic, navigation, SLAM, RealSense ------------
# Every package below was checked in the arm64 index of packages.ros.org (noble).
RUN apt-get update && apt-get install -y --no-install-recommends \
        ros-jazzy-desktop \
        ros-jazzy-ros-gz \
        ros-jazzy-gz-ros2-control \
        ros-jazzy-navigation2 \
        ros-jazzy-nav2-bringup \
        ros-jazzy-nav2-smac-planner \
        ros-jazzy-nav2-mppi-controller \
        ros-jazzy-rtabmap-ros \
        ros-jazzy-slam-toolbox \
        ros-jazzy-robot-localization \
        ros-jazzy-imu-filter-madgwick \
        ros-jazzy-depthimage-to-laserscan \
        ros-jazzy-pointcloud-to-laserscan \
        ros-jazzy-octomap-server \
        ros-jazzy-librealsense2 \
        ros-jazzy-realsense2-camera \
        ros-jazzy-realsense2-description \
        ros-jazzy-ackermann-msgs \
        ros-jazzy-ros2-control \
        ros-jazzy-ros2-controllers \
        ros-jazzy-twist-mux \
        ros-jazzy-teleop-twist-keyboard \
        ros-jazzy-teleop-twist-joy \
        ros-jazzy-joy \
        ros-jazzy-xacro \
        ros-jazzy-robot-state-publisher \
        ros-jazzy-joint-state-publisher \
        ros-jazzy-tf2-tools \
        ros-jazzy-rqt-tf-tree \
        ros-jazzy-image-transport-plugins \
        ros-jazzy-image-proc \
        ros-jazzy-depth-image-proc \
        ros-jazzy-topic-tools \
        ros-jazzy-rosbag2-storage-mcap \
        ros-jazzy-foxglove-bridge \
        ros-jazzy-rmw-cyclonedds-cpp \
        ros-jazzy-rmw-zenoh-cpp \
    && rm -rf /var/lib/apt/lists/*

# --- Development tools, I2C / PCA9685, camera and USB utilities -------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        python3-colcon-common-extensions \
        python3-colcon-mixin \
        python3-rosdep \
        python3-vcstool \
        python3-pip \
        python3-dev \
        python3-smbus \
        python3-smbus2 \
        i2c-tools \
        libi2c-dev \
        usbutils \
        v4l-utils \
        git \
        sudo \
        build-essential \
        cmake \
        gdb \
        vim \
        nano \
        tmux \
        htop \
        less \
        bash-completion \
        iputils-ping \
        iproute2 \
        net-tools \
        mesa-utils \
    && rm -rf /var/lib/apt/lists/*

# PCA9685 Python drivers (Adafruit), pinned. Installed system-wide, outside the
# mounted home. Ubuntu 24.04 marks system Python as externally managed.
RUN pip3 install --no-cache-dir --break-system-packages \
        adafruit-circuitpython-pca9685==3.4.22 \
        adafruit-circuitpython-servokit==1.3.24 \
        adafruit-blinka==10.4.0 \
        Jetson.GPIO==2.1.13

# rosdep: the base image already ran `rosdep init`; make sure the sources list exists.
RUN [ -f /etc/ros/rosdep/sources.list.d/20-default.list ] || rosdep init

# --- Host device groups ------------------------------------------------------
# "name:gid" pairs from the host (set by build.sh), so groups added at runtime
# have names in the container. A GID already used in the image is left as is.
ARG HOST_GROUPS=""
RUN set -eu; \
    for pair in ${HOST_GROUPS}; do \
        name="${pair%%:*}"; gid="${pair##*:}"; \
        if getent group "$gid" >/dev/null; then continue; fi; \
        if getent group "$name" >/dev/null; then groupmod -g "$gid" "$name"; \
        else groupadd -g "$gid" "$name"; fi; \
    done

# --- Non-root user matching the host UID/GID ---------------------------------
# Ubuntu 24.04 ships a user "ubuntu" with UID/GID 1000; remove whatever already
# owns the requested IDs, then create the user. Device groups (video, i2c,
# dialout, plugdev, render) are added at runtime by numeric host GID in run.sh.
RUN set -eux; \
    if existing=$(getent passwd "${USER_UID}" | cut -d: -f1); then userdel -r "$existing" || true; fi; \
    if existing=$(getent group "${USER_GID}" | cut -d: -f1); then groupdel "$existing" || true; fi; \
    groupadd --gid "${USER_GID}" "${USERNAME}"; \
    useradd --uid "${USER_UID}" --gid "${USER_GID}" --shell /bin/bash --no-create-home \
        --home-dir "/home/${USERNAME}" "${USERNAME}"; \
    echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}"; \
    chmod 0440 "/etc/sudoers.d/${USERNAME}"

# Shell configuration lives outside the home (the home is a host mount).
COPY docker/ros_env.sh /etc/profile.d/99-ros-env.sh
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod 0644 /etc/profile.d/99-ros-env.sh && chmod 0755 /usr/local/bin/entrypoint.sh \
    && echo '[ -f /etc/profile.d/99-ros-env.sh ] && . /etc/profile.d/99-ros-env.sh' >> /etc/bash.bashrc

USER ${USERNAME}
WORKDIR /home/${USERNAME}/ros2_ws

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]
