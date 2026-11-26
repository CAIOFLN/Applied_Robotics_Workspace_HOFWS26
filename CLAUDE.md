# CLAUDE.md

## Project: Applied-Robotics

Multi-robot system in which two UGVs cooperatively explore and map an unknown indoor environment as fast as possible. Target features:

- Autonomous allocation of exploration targets
- Map merging and information exchange between robots
- Coordinated navigation to avoid redundant exploration
- Dynamic task reallocation if a robot gets stuck or fails

This repository contains a ROS 2 Jazzy environment in a Docker container, with a navigation stack that runs locally on each robot's onboard computer. The setup must be reproducible on both robots with exactly the same configuration. Only per-robot values (name, calibration) may differ.

## Hardware (per robot)

Platform: adapted MuSHR (mushr.io) car with **Ackermann steering** and four wheels. Some components differ from the original, so do not assume MuSHR defaults.

| Item | Details |
|---|---|
| Onboard computer | NVIDIA Jetson Orin Nano, Ubuntu 24.04 (arm64). Expected JetPack 7.2; verify with `cat /etc/nv_tegra_release` |
| Camera | Intel RealSense D435 (USB), no IMU, on both robots |
| PWM board | PCA9685 on the I2C bus |
| Steering | 1 servo motor on the PCA9685 |
| Drive | 1 brushless motor with an ESC, commanded by PWM from the PCA9685 |

**There is no lidar and there are no wheel encoders.** The RealSense is the only exteroceptive sensor.

Unknown, do not guess (ask the user):

- I2C bus number and PCA9685 address (check with `i2cdetect`; 0x40 is the chip's default)
- PCA9685 channels for servo and motor
- ESC model, PWM frequency, neutral/min/max pulse widths, steering limits
- Wheelbase, track width, wheel radius, camera mounting pose

Robot names: `ugv1` and `ugv2` (host `ugv2-appliedrobotics` is `ugv2`).

## Localization and mapping constraints

- There is no wheel odometry. Do not configure any node that expects it, and do not present commanded throttle as measured velocity.
- Use RTAB-Map with RGB-D visual odometry as the default for odometry and SLAM.
- If the camera has an IMU, fuse it with visual odometry (`robot_localization`). The setup must also work without an IMU.
- `depthimage_to_laserscan` gives only a narrow, short-range scan. Use it with `slam_toolbox` only as an alternative.
- Navigation must handle loss of visual tracking by stopping the robot.

## Multi-robot conventions

- Same `ROS_DOMAIN_ID` on both robots
- Every node, topic and action is namespaced by robot name
- TF frames must not collide between robots
- Clocks must be synchronized (e.g. `chrony`)
- Avoid sending raw images or point clouds over Wi-Fi

## Navigation constraints

The robots cannot rotate in place. Configure planners, controllers and recovery behaviors for Ackermann kinematics with a minimum turning radius (e.g. Smac Hybrid-A* and MPPI with the Ackermann motion model; no spin recovery).