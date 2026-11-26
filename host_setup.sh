#!/bin/bash
# One-time host setup for each robot (Jetson Orin Nano, Ubuntu 24.04).
# Run on the HOST, not in the container:  ./host_setup.sh
# Needs sudo. Safe to run more than once.
set -euo pipefail

USER_NAME="$(id -un)"

echo "== 1. RealSense udev rule (USB access for the non-root container user) =="
# ros-jazzy-librealsense2 uses the userspace RSUSB (libusb) backend, so no kernel
# patches are needed; the user only needs read/write access to Intel USB devices.
sudo tee /etc/udev/rules.d/99-realsense-libusb.rules >/dev/null <<'RULES'
# Intel RealSense (vendor 8086): access for plugdev and video members.
SUBSYSTEMS=="usb", ATTRS{idVendor}=="8086", MODE="0666", GROUP="plugdev"
KERNEL=="video*", ATTRS{idVendor}=="8086", MODE="0666", GROUP="video"
KERNEL=="hidraw*", ATTRS{idVendor}=="8086", MODE="0666", GROUP="plugdev"
RULES
sudo udevadm control --reload-rules
sudo udevadm trigger

echo "== 2. I2C access for the PCA9685 =="
if ! getent group i2c >/dev/null; then
    sudo groupadd --system i2c
fi
sudo tee /etc/udev/rules.d/60-i2c.rules >/dev/null <<'RULES'
KERNEL=="i2c-[0-9]*", GROUP="i2c", MODE="0660"
RULES
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=i2c || true

echo "== 3. Host user in device groups =="
for group in video i2c dialout plugdev docker; do
    if getent group "$group" >/dev/null && ! id -nG "$USER_NAME" | tr ' ' '\n' | grep -qx "$group"; then
        sudo usermod -aG "$group" "$USER_NAME"
        echo "Added $USER_NAME to '$group' (log out and in again to apply)."
    fi
done

echo "== 4. Time synchronisation (chrony) =="
if ! command -v chronyc >/dev/null 2>&1; then
    sudo apt-get update && sudo apt-get install -y chrony
fi
sudo systemctl enable --now chrony
echo "chrony is running. To sync the robots with each other offline, see README (Time sync)."

echo "== 5. NVIDIA container runtime =="
if docker info --format '{{json .Runtimes}}' 2>/dev/null | grep -q '"nvidia"'; then
    echo "Docker 'nvidia' runtime found."
else
    echo "WARNING: Docker has no 'nvidia' runtime. Install nvidia-container-toolkit and run:"
    echo "  sudo nvidia-ctk runtime configure --runtime=docker && sudo systemctl restart docker"
fi

echo "== 6. Per-robot configuration =="
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [ ! -f "$REPO_ROOT/.env" ]; then
    cp "$REPO_ROOT/.env.example" "$REPO_ROOT/.env"
    echo "Created .env from .env.example. Edit ROBOT_NAME and the other values."
fi

echo "Host setup finished."
