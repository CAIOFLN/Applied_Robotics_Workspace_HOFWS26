# ROS environment for every shell in the container (login and interactive).
# Installed to /etc/profile.d/ and sourced from /etc/bash.bashrc.

if [ -f /opt/ros/jazzy/setup.bash ]; then
    . /opt/ros/jazzy/setup.bash
fi

# Workspace overlay, once it has been built with colcon.
if [ -f "$HOME/ros2_ws/install/setup.bash" ]; then
    . "$HOME/ros2_ws/install/setup.bash"
fi

if [ -f /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash ]; then
    . /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash
fi

export ROS_AUTOMATIC_DISCOVERY_RANGE="${ROS_AUTOMATIC_DISCOVERY_RANGE:-SUBNET}"
export PS1="[${ROBOT_NAME:-ros}] \u@\h:\w\$ "
