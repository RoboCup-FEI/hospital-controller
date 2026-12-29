# syntax=docker/dockerfile:1
# Copyright (c) 2026 Siemens Healthineers AG
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Complete Hospital Controller application (controllers, robots, logger, RViz)
# in a single image.
#
# Build:
#   docker build -t hospital-controller .
#
# Run with the RViz operator panel on an X11 host. If the display is refused,
# run `xhost +local:` on the host first:
#   mkdir -p hospital_logs
#   docker run --rm -it --init --name hospital \
#     -e DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix \
#     -v "$PWD/hospital_logs:/home/ubuntu/hospital_logs" \
#     hospital-controller
#
# RViz renders on the CPU unless a GPU is passed in. Add these options:
#   Intel/AMD (also hybrid laptops):
#     --device /dev/dri --group-add "$(stat -c %g /dev/dri/renderD128)"
#   NVIDIA (requires the NVIDIA Container Toolkit):
#     --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all \
#     -e __NV_PRIME_RENDER_OFFLOAD=1 -e __GLX_VENDOR_LIBRARY_NAME=nvidia
#
# Run without a display:
#   docker run --rm -it --init --name hospital hospital-controller \
#     ros2 launch hospital_bringup bringup.launch.py use_rviz:=false
#
# Send commands to the running application:
#   docker exec -it hospital /ros_entrypoint.sh ros2 topic list
#
# To reach ROS 2 nodes outside the container, add `--network host --ipc host`
# and use the same ROS_DOMAIN_ID on both sides.

ARG ROS_DISTRO=jazzy

# Keep only the package manifests, so that source edits do not invalidate the
# dependency layers below.
FROM ros:${ROS_DISTRO}-ros-base AS manifests
COPY src /ws/src
RUN find /ws/src -type f ! -name package.xml -delete

# Compile the workspace.
FROM ros:${ROS_DISTRO}-ros-base AS builder
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /ws
COPY --from=manifests /ws/src src
# Also resolve the runtime packages here, so the final image needs no rosdep.
RUN apt-get update \
  && rosdep update --rosdistro "${ROS_DISTRO}" \
  && rosdep install --from-paths src --ignore-src -y \
    -t buildtool -t buildtool_export -t build -t build_export \
  && rosdep keys --from-paths src --ignore-src -t exec > /tmp/runtime-keys.txt \
  && xargs rosdep resolve < /tmp/runtime-keys.txt \
    | grep -v '^#' | tr ' ' '\n' | sort -u > /runtime-deps.txt \
  && rm -rf /var/lib/apt/lists/*
COPY src src
RUN source "/opt/ros/${ROS_DISTRO}/setup.bash" \
  && colcon build --merge-install --install-base /opt/hospital \
    --cmake-args -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF

# Runtime image: no compiler toolchain setup, sources or build tree.
FROM ros:${ROS_DISTRO}-ros-core AS runtime
COPY --from=builder /runtime-deps.txt /tmp/runtime-deps.txt
RUN apt-get update \
  && xargs apt-get install -y --no-install-recommends < /tmp/runtime-deps.txt \
  && rm -rf /var/lib/apt/lists/* /tmp/runtime-deps.txt
COPY --from=builder /opt/hospital /opt/hospital
COPY LICENSE NOTICE THIRD_PARTY_LICENSES.md /usr/share/doc/hospital-controller/
COPY --chmod=755 <<'EOF' /ros_entrypoint.sh
#!/bin/bash
set -e
source /opt/hospital/setup.bash
# RViz hangs at startup if Mesa selects a GPU driver without device access, so
# fall back to software rendering when no GPU device is usable.
gpu=
for device in /dev/dri/renderD* /dev/nvidiactl; do
  if [ -w "$device" ]; then gpu=1; fi
done
if [ -z "$gpu" ]; then export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"; fi
exec "$@"
EOF

# `ubuntu` (UID 1000) is provided by the base image. The log directory must
# exist with its ownership so that named volumes are writable.
USER ubuntu
WORKDIR /home/ubuntu
RUN mkdir hospital_logs
# Qt cannot share memory with the host X server from inside a container.
ENV HOME=/home/ubuntu QT_X11_NO_MITSHM=1

# SIGINT is what Ctrl+C sends: `docker stop` then shuts the launch down cleanly.
STOPSIGNAL SIGINT
ENTRYPOINT ["/ros_entrypoint.sh"]
CMD ["ros2", "launch", "hospital_bringup", "bringup.launch.py"]
