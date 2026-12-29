# Hospital Controller (ROS 2)

Hospital Controller simulates a hospital environment for the Healthcare
Challenge at RoboCup 2027, with ROS 2 interfaces, simulated robots, and an
RViz visualization.

**Maintenance notice:** Siemens Healthineers will not maintain this project.
Issues, contributions, and security reports are not guaranteed to receive a
response or updates.

See the [main project guide](src/hospital_bringup/README.md) for requirements,
build and launch instructions, and package documentation.

## Docker

The [Dockerfile](Dockerfile) packages the complete application, including RViz,
into one image, so ROS 2 is not needed on the host. Build it from the
repository root:

```bash
docker build -t hospital-controller .
```

Start the application on a Linux host with an X11 display:

```bash
mkdir -p hospital_logs
docker run --rm -it --init --name hospital \
  -e DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix \
  -v "$PWD/hospital_logs:/home/ubuntu/hospital_logs" \
  hospital-controller
```

Activity recordings are saved to `hospital_logs/`. The container runs as user
ID 1000, which needs write access to that directory. If the display is refused,
run `xhost +local:` on the host first.

RViz renders on the CPU by default. To use a GPU, add one of these sets of
options before the image name:

```bash
# NVIDIA (requires the NVIDIA Container Toolkit)
  --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all \
  -e __NV_PRIME_RENDER_OFFLOAD=1 -e __GLX_VENDOR_LIBRARY_NAME=nvidia \

# Intel or AMD
  --device /dev/dri --group-add "$(stat -c %g /dev/dri/renderD128)" \
```

To run without a display:

```bash
docker run --rm -it --init --name hospital hospital-controller \
  ros2 launch hospital_bringup bringup.launch.py use_rviz:=false
```

To send commands to the running application, use a second terminal:

```bash
docker exec -it hospital /ros_entrypoint.sh ros2 topic list
```

## License and Community

The public ROS 2 packages are licensed under GPL-3.0-or-later; see the
[license text](LICENSE), the [notice file](NOTICE), and the
[third-party notices](THIRD_PARTY_LICENSES.md).

For project contacts and community expectations, see
[Maintainer.md](Maintainer.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
To contribute, see [CONTRIBUTING.md](CONTRIBUTING.md). To report a security
issue, see [SECURITY.md](SECURITY.md).

The [combined SBOM](sbom/hospital-controller.cdx.json) uses CycloneDX 1.6 and
records project packages plus the installed versions of their direct APT
dependencies

The code of conduct is copied from
[SHIELD-DAVE](https://github.com/Siemens-Healthineers/SHIELD-DAVE/blob/main/CODE_OF_CONDUCT.md);
it is relicensed here under GPL-3.0-or-later with permission. The
[upstream license](https://github.com/Siemens-Healthineers/SHIELD-DAVE/blob/main/LICENSE.md)
applies to the original source.

## Trademarks

Siemens Healthineers and the Siemens Healthineers logo are trademarks of
Siemens Healthineers AG. The GPL-3.0-or-later license does not grant any rights to use
these trademarks.
